-- Centsy sync server (M5.2, ADR-044).
--
-- The server is the sync hub and ordering authority, never a source of live
-- reads (CLOUD_SYNC_ARCHITECTURE section 1). It stores each synced aggregate
-- (a transaction with its entries, an account, a budget with its lines, ...)
-- as one JSON record, numbered from a per-user counter, and is reached only
-- through two functions called with the user's own sign-in token:
--
--   public.sync_push(device_id, schema_version, changes) -> {results}
--   public.sync_pull(since, page_size) -> {changes, next_cursor, has_more,
--                                          resync_required}
--
-- The tables live in a schema the API does not expose and grant nothing to
-- the client roles; row-level security is on as a second wall.

create schema centsy_sync;
revoke all on schema centsy_sync from public, anon, authenticated;

-- Aggregates that sync (DATABASE_SCHEMA [S] tables). Children travel inside
-- their parent: ledger entries in `transaction`, budget lines in `budget`.
-- Profile-scoped settings are one `settings` record per profile.
create function centsy_sync.is_entity(entity text) returns boolean
language sql immutable set search_path = '' as $$
  select entity in (
    'profile', 'account', 'category', 'transaction', 'debt', 'budget',
    'savings_goal', 'goal_allocation', 'recurring_template',
    'reconciliation', 'exchange_rate', 'attachment', 'settings', 'device'
  )
$$;

create function centsy_sync.is_uuid(value text) returns boolean
language sql immutable set search_path = '' as $$
  select value ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
$$;

-- One row per user: the last server_version handed out (each change gets the
-- next one, so versions are also the pull cursor) and the highest version
-- among tombstones pruned so far (a device behind it must resync in full).
create table centsy_sync.user_state (
  user_id uuid primary key references auth.users (id) on delete cascade,
  last_version bigint not null default 0 check (last_version >= 0),
  pruned_through bigint not null default 0
    check (pruned_through between 0 and last_version)
);

-- The latest state of every aggregate. A delete keeps a tombstone without
-- the data: the payload is removed from the server at once.
create table centsy_sync.records (
  user_id uuid not null references auth.users (id) on delete cascade,
  entity text not null check (centsy_sync.is_entity(entity)),
  id uuid not null,
  server_version bigint not null check (server_version > 0),
  deleted boolean not null,
  payload jsonb,
  schema_version integer not null check (schema_version >= 1),
  hlc text not null check (length(hlc) between 1 and 64),
  device_id uuid not null,
  server_updated_at timestamptz not null default now(),
  primary key (user_id, entity, id),
  check (deleted = (payload is null)),
  check (payload is null or jsonb_typeof(payload) = 'object')
);
-- The pull feed: one user's records in version order.
create unique index records_feed on centsy_sync.records (user_id, server_version);
create index records_tombstones on centsy_sync.records (server_updated_at)
  where deleted;

-- Idempotency ledger: the answer given to each change, so a retried push
-- gets the same answer instead of applying twice. Pruned after 30 days.
create table centsy_sync.processed_changes (
  user_id uuid not null references auth.users (id) on delete cascade,
  change_id uuid not null,
  result jsonb not null,
  processed_at timestamptz not null default now(),
  primary key (user_id, change_id)
);
create index processed_changes_age on centsy_sync.processed_changes (processed_at);

alter table centsy_sync.user_state enable row level security;
alter table centsy_sync.records enable row level security;
alter table centsy_sync.processed_changes enable row level security;
create policy user_state_owner on centsy_sync.user_state
  for select to authenticated using (user_id = (select auth.uid()));
create policy records_owner on centsy_sync.records
  for select to authenticated using (user_id = (select auth.uid()));
create policy processed_changes_owner on centsy_sync.processed_changes
  for select to authenticated using (user_id = (select auth.uid()));
revoke all on all tables in schema centsy_sync from public, anon, authenticated;

-- Why a transaction payload cannot be stored, or null if it can: entries
-- must be at least two objects with a non-zero whole `amount_minor` and a
-- three-letter `currency_code`, summing to zero per currency (invariant L1,
-- FINANCIAL_ENGINE section 2). Sums are numeric, so they cannot overflow.
create function centsy_sync.transaction_problem(payload jsonb) returns text
language plpgsql immutable set search_path = '' as $$
declare
  entry jsonb;
  amount numeric;
  n integer := 0;
begin
  if jsonb_typeof(payload -> 'entries') is distinct from 'array' then
    return 'entries_missing';
  end if;
  for entry in select value from jsonb_array_elements(payload -> 'entries') loop
    n := n + 1;
    if jsonb_typeof(entry) <> 'object'
       or jsonb_typeof(entry -> 'amount_minor') is distinct from 'number'
       or jsonb_typeof(entry -> 'currency_code') is distinct from 'string'
       or (entry ->> 'currency_code') !~ '^[A-Z]{3}$' then
      return 'entry_invalid';
    end if;
    amount := (entry -> 'amount_minor')::numeric;
    if amount <> trunc(amount) or amount = 0
       or amount not between -9223372036854775808 and 9223372036854775807 then
      return 'entry_invalid';
    end if;
  end loop;
  if n < 2 then
    return 'entries_too_few';
  end if;
  if exists (
    select 1 from jsonb_array_elements(payload -> 'entries') e
    group by e.value ->> 'currency_code'
    having sum((e.value -> 'amount_minor')::numeric) <> 0
  ) then
    return 'unbalanced';
  end if;
  return null;
end
$$;

-- Applies one change for [user_id] and returns its result. The caller holds
-- the lock on the user's user_state row, so versions are handed out, and
-- become visible, in order.
create function centsy_sync.apply_change(
  user_id uuid, device_id uuid, schema_version integer, change jsonb
) returns jsonb
language plpgsql set search_path = '' as $$
<<fn>>
declare
  change_id uuid;
  entity text := change ->> 'entity';
  id uuid;
  op text := change ->> 'op';
  base bigint;
  payload jsonb := change -> 'payload';
  hlc text := change ->> 'hlc';
  problem text;
  prior jsonb;
  existing centsy_sync.records;
  version bigint;
  result jsonb;
begin
  if jsonb_typeof(change) is distinct from 'object'
     or jsonb_typeof(change -> 'change_id') is distinct from 'string'
     or not centsy_sync.is_uuid(change ->> 'change_id') then
    -- Without a change id there is nothing to remember the answer under.
    return jsonb_build_object(
      'change_id', case when jsonb_typeof(change) = 'object'
                        then change -> 'change_id' end,
      'status', 'rejected', 'reason', 'change_invalid');
  end if;
  change_id := (change ->> 'change_id')::uuid;

  select p.result into prior from centsy_sync.processed_changes p
  where p.user_id = apply_change.user_id and p.change_id = fn.change_id;
  if found then
    return prior || jsonb_build_object(
      'status', 'duplicate', 'first_status', prior -> 'status');
  end if;

  if jsonb_typeof(change -> 'entity') is distinct from 'string'
     or not centsy_sync.is_entity(entity) then
    problem := 'entity_unknown';
  elsif jsonb_typeof(change -> 'id') is distinct from 'string'
        or not centsy_sync.is_uuid(change ->> 'id') then
    problem := 'id_invalid';
  elsif jsonb_typeof(change -> 'op') is distinct from 'string'
        or op not in ('upsert', 'delete') then
    problem := 'op_invalid';
  elsif coalesce(jsonb_typeof(change -> 'base_server_version'), 'null') <> 'null'
        -- CASE, not AND: SQL does not promise to skip the cast otherwise.
        and not (case
          when jsonb_typeof(change -> 'base_server_version') = 'number'
               and (change ->> 'base_server_version') ~ '^[1-9][0-9]{0,18}$'
          then (change ->> 'base_server_version')::numeric
               <= 9223372036854775807
          else false end) then
    problem := 'base_invalid';
  elsif jsonb_typeof(change -> 'hlc') is distinct from 'string'
        or length(hlc) not between 1 and 64 then
    problem := 'hlc_invalid';
  elsif op = 'upsert' then
    if jsonb_typeof(payload) is distinct from 'object' then
      problem := 'payload_invalid';
    elsif octet_length(payload::text) > 65536 then
      problem := 'payload_too_large';
    elsif not (case
            when jsonb_typeof(payload -> 'id') = 'string'
                 and centsy_sync.is_uuid(payload ->> 'id')
            then (payload ->> 'id')::uuid = (change ->> 'id')::uuid
            else false end) then
      problem := 'payload_id_mismatch';
    elsif entity = 'transaction' then
      problem := centsy_sync.transaction_problem(payload);
    end if;
  end if;

  if problem is not null then
    result := jsonb_build_object(
      'change_id', change_id, 'status', 'rejected', 'reason', problem);
  else
    id := (change ->> 'id')::uuid;
    base := (change ->> 'base_server_version')::bigint;
    select * into existing from centsy_sync.records r
    where r.user_id = apply_change.user_id and r.entity = fn.entity
      and r.id = fn.id
    for update;

    if (found and base is distinct from existing.server_version)
       or (not found and base is not null) then
      -- The change was made from another version than the server's: the
      -- server keeps its own (CLOUD_SYNC section 5) and sends it back.
      result := jsonb_build_object(
        'change_id', change_id, 'status', 'conflict',
        'server_version', existing.server_version,
        'server_deleted', existing.deleted,
        'server_hlc', existing.hlc);
      insert into centsy_sync.processed_changes (user_id, change_id, result)
      values (apply_change.user_id, change_id, result);
      return result || jsonb_build_object('server_payload', existing.payload);
    end if;

    update centsy_sync.user_state s set last_version = s.last_version + 1
    where s.user_id = apply_change.user_id
    returning s.last_version into version;

    insert into centsy_sync.records as r (
      user_id, entity, id, server_version, deleted, payload, schema_version,
      hlc, device_id
    ) values (
      apply_change.user_id, entity, id, version, op = 'delete',
      case when op = 'upsert' then payload end,
      apply_change.schema_version, hlc, apply_change.device_id
    )
    on conflict on constraint records_pkey do update set
      server_version = excluded.server_version,
      deleted = excluded.deleted,
      payload = excluded.payload,
      schema_version = excluded.schema_version,
      hlc = excluded.hlc,
      device_id = excluded.device_id,
      server_updated_at = now();

    result := jsonb_build_object(
      'change_id', change_id, 'status', 'applied', 'server_version', version);
  end if;

  insert into centsy_sync.processed_changes (user_id, change_id, result)
  values (apply_change.user_id, change_id, result);
  return result;
end
$$;

-- Push up to 200 changes, applied in order in one database transaction.
-- Each gets its own result: applied, duplicate (already processed: the first
-- answer, repeated), conflict (made from an older version: the server's copy
-- comes back) or rejected (invalid: the reason comes back). A malformed call
-- fails as a whole and stores nothing.
create function public.sync_push(
  device_id uuid, schema_version integer, changes jsonb
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  change jsonb;
  results jsonb := '[]'::jsonb;
begin
  if me is null then
    raise exception 'sign in to sync' using errcode = '28000';
  end if;
  if sync_push.device_id is null then
    raise exception 'device_id is required' using errcode = '22023';
  end if;
  if sync_push.schema_version is null or sync_push.schema_version < 1 then
    raise exception 'schema_version must be 1 or more' using errcode = '22023';
  end if;
  if jsonb_typeof(changes) is distinct from 'array' then
    raise exception 'changes must be a list' using errcode = '22023';
  end if;
  if jsonb_array_length(changes) > 200 then
    raise exception 'at most 200 changes per push' using errcode = '54000';
  end if;

  insert into centsy_sync.user_state (user_id) values (me)
  on conflict do nothing;
  -- One push at a time per user, held to the end of the transaction.
  perform 1 from centsy_sync.user_state where user_id = me for update;

  for change in
    select c.value from jsonb_array_elements(changes) with ordinality c
    order by c.ordinality
  loop
    results := results || jsonb_build_array(centsy_sync.apply_change(
      me, sync_push.device_id, sync_push.schema_version, change));
  end loop;
  return jsonb_build_object('results', results);
end
$$;

-- Changes after [since] (a server_version; 0 for everything), oldest first,
-- at most [page_size] (1 to 1000). `resync_required` means incremental
-- pulling cannot be trusted: tombstones the device has not seen were pruned,
-- or the cursor is ahead of the server (CLOUD_SYNC section 6).
create function public.sync_pull(since bigint default 0, page_size integer default 500)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  size integer := least(greatest(coalesce(page_size, 500), 1), 1000);
  state centsy_sync.user_state;
  changes jsonb;
  last_seen bigint;
begin
  if me is null then
    raise exception 'sign in to sync' using errcode = '28000';
  end if;
  if since is null or since < 0 then
    raise exception 'since must be 0 or more' using errcode = '22023';
  end if;

  select * into state from centsy_sync.user_state where user_id = me;
  if since > coalesce(state.last_version, 0)
     or (since > 0 and since < coalesce(state.pruned_through, 0)) then
    return jsonb_build_object('changes', '[]'::jsonb, 'next_cursor', since,
      'has_more', false, 'resync_required', true);
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'entity', r.entity, 'id', r.id,
           'op', case when r.deleted then 'delete' else 'upsert' end,
           'server_version', r.server_version, 'payload', r.payload,
           'schema_version', r.schema_version, 'hlc', r.hlc,
           'device_id', r.device_id, 'server_updated_at', r.server_updated_at)
         order by r.server_version), '[]'::jsonb),
         max(r.server_version)
    into changes, last_seen
  from (
    select * from centsy_sync.records
    where user_id = me and server_version > since
    order by server_version limit size
  ) r;

  return jsonb_build_object(
    'changes', changes,
    'next_cursor', coalesce(last_seen, since),
    'has_more', last_seen is not null and exists (
      select 1 from centsy_sync.records
      where user_id = me and server_version > last_seen),
    'resync_required', false);
end
$$;

revoke all on function public.sync_push(uuid, integer, jsonb) from public, anon;
revoke all on function public.sync_pull(bigint, integer) from public, anon;
grant execute on function public.sync_push(uuid, integer, jsonb) to authenticated;
grant execute on function public.sync_pull(bigint, integer) to authenticated;

-- Housekeeping, never callable by the app: drops tombstones older than
-- [tombstone_age] (devices behind them must resync in full) and remembered
-- answers older than [ledger_age]. Returns the number of tombstones dropped.
create function centsy_sync.prune(
  tombstone_age interval default '180 days',
  ledger_age interval default '30 days'
) returns integer
language plpgsql set search_path = '' as $$
declare
  dropped integer;
begin
  with gone as (
    delete from centsy_sync.records
    where deleted and server_updated_at < now() - tombstone_age
    returning user_id, server_version
  ), highest as (
    select user_id, max(server_version) as version, count(*) as n
    from gone group by user_id
  ), marked as (
    update centsy_sync.user_state s
    set pruned_through = greatest(s.pruned_through, h.version)
    from highest h where s.user_id = h.user_id
    returning h.n
  )
  select coalesce(sum(n), 0) into dropped from marked;

  delete from centsy_sync.processed_changes
  where processed_at < now() - ledger_age;
  return dropped;
end
$$;
revoke all on all functions in schema centsy_sync from public, anon, authenticated;

-- Run the housekeeping daily.
create extension if not exists pg_cron;
select cron.schedule('centsy-sync-prune', '17 3 * * *',
  'select centsy_sync.prune()');
