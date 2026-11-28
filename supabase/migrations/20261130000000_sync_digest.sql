-- Centsy sync: integrity digests and the full resync (M5.8b, ADR-054).
--
-- public.sync_digest(exclude) -> {feed_version, pruned_through, entities,
--                                 balances}
--   What the server holds for the caller, in short (CLOUD_SYNC_ARCHITECTURE
--   section 8), for comparing with a device's own digest:
--   * entities: per kind of record, the count of live (not deleted)
--     records and the md5 of their `id:server_version`, ordered by id and
--     joined by commas;
--   * balances: per account and currency, the sum of the postings
--     (`amount_minor`, as text) of the live transactions;
--   * feed_version: the newest server version among the records held (a
--     device whose pull cursor is behind it has not pulled everything);
--   * pruned_through: the newest tombstone dropped (as on sync_pull).
--   Records listed in [exclude] ({entity, id} objects, at most 1000: the
--   device's records waiting to be sent or for the user) are left out.
--
-- public.sync_pull also answers `pruned_through` now: a device resyncing in
-- full takes a record it synced at or below it, which the server no longer
-- holds, as deleted elsewhere (section 6).

create function public.sync_digest(exclude jsonb default '[]'::jsonb)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  state centsy_sync.user_state;
  entities jsonb;
  balances jsonb;
  feed bigint;
begin
  if me is null then
    raise exception 'sign in to sync' using errcode = '28000';
  end if;
  if jsonb_typeof(exclude) is distinct from 'array' then
    raise exception 'exclude must be a list' using errcode = '22023';
  end if;
  if jsonb_array_length(exclude) > 1000 then
    raise exception 'at most 1000 records to exclude' using errcode = '54000';
  end if;
  if exists (
    select 1 from jsonb_array_elements(exclude) x
    where jsonb_typeof(x.value) is distinct from 'object'
       or jsonb_typeof(x.value -> 'entity') is distinct from 'string'
       or jsonb_typeof(x.value -> 'id') is distinct from 'string'
  ) then
    raise exception 'exclude holds {entity, id} objects' using errcode = '22023';
  end if;

  select * into state from centsy_sync.user_state where user_id = me;
  select max(r.server_version) into feed
  from centsy_sync.records r where r.user_id = me;

  with skipped as (
    select distinct x.value ->> 'entity' as entity,
           lower(x.value ->> 'id') as id
    from jsonb_array_elements(exclude) x
  ), live as materialized (
    select r.entity, r.id, r.server_version, r.payload
    from centsy_sync.records r
    left join skipped s on s.entity = r.entity and s.id = r.id::text
    where r.user_id = me and not r.deleted and s.entity is null
  ), kinds as (
    select coalesce(jsonb_object_agg(g.entity, jsonb_build_object(
             'count', g.n, 'hash', g.hash)), '{}'::jsonb) as value
    from (
      select l.entity, count(*) as n,
             md5(string_agg(l.id::text || ':' || l.server_version::text, ','
                            order by l.id)) as hash
      from live l group by l.entity
    ) g
  ), sums as (
    select coalesce(jsonb_agg(jsonb_build_object(
             'account_id', b.account_id, 'currency_code', b.currency_code,
             'balance_minor', b.total::text)
           order by b.account_id, b.currency_code), '[]'::jsonb) as value
    from (
      select e.value ->> 'account_id' as account_id,
             e.value ->> 'currency_code' as currency_code,
             sum((e.value -> 'amount_minor')::numeric) as total
      from live l cross join jsonb_array_elements(l.payload -> 'entries') e
      where l.entity = 'transaction'
        and jsonb_typeof(e.value -> 'account_id') = 'string'
      group by 1, 2
    ) b
  )
  select kinds.value, sums.value into entities, balances from kinds, sums;

  return jsonb_build_object(
    'feed_version', coalesce(feed, 0),
    'pruned_through', coalesce(state.pruned_through, 0),
    'entities', entities,
    'balances', balances);
end
$$;

revoke all on function public.sync_digest(jsonb) from public, anon;
grant execute on function public.sync_digest(jsonb) to authenticated;

-- As in 20261127000000_sync_server.sql, answering `pruned_through` too.
create or replace function public.sync_pull(since bigint default 0, page_size integer default 500)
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
      'has_more', false, 'resync_required', true,
      'pruned_through', coalesce(state.pruned_through, 0));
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
    'resync_required', false,
    'pruned_through', coalesce(state.pruned_through, 0));
end
$$;
