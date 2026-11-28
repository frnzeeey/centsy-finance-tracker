-- Centsy entitlements (M6.2, ADR-056).
--
-- What each account has bought, the claims the `entitlement` Edge
-- Function signs for the app, and the server-side gate on the cloud
-- (FREEMIUM_STRATEGY section 6, R-06): sync and backup uploads need an
-- active Pro subscription, whatever the client claims.
--
-- Rows are written only by the server: the store verification of M6.3
-- (Google Play, later the Microsoft Store) and, until then, an operator
-- (`source = 'server'`). Clients can read their own state only through
-- public.entitlement_claims(), never the table.
--
-- The gate is built and tested enforced but stays off
-- (centsy_billing.settings.enforce_cloud = false) until Pro can be bought
-- (M6.3), like the app's own limits (ADR-055): refusing with no way to
-- upgrade would only take features away.

create schema centsy_billing;
revoke all on schema centsy_billing from public, anon, authenticated;

-- One row per purchase. Lifetime has no end; a subscription ends at
-- `expires_at`, or at `grace_until` while the store is retrying a payment.
-- A refund or revocation sets `revoked_at`. Deleting the account deletes
-- its rows (the store purchase itself is restored from the store, M6.3).
create table centsy_billing.entitlements (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  tier text not null check (tier in ('lifetime', 'pro')),
  source text not null check (source in ('play', 'msstore', 'server')),
  product_id text not null check (length(product_id) between 1 and 200),
  expires_at timestamptz,
  grace_until timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, source, product_id),
  constraint entitlements_period check ((tier = 'lifetime') = (expires_at is null)),
  constraint entitlements_grace check (
    grace_until is null or (expires_at is not null and grace_until >= expires_at))
);
create index entitlements_user on centsy_billing.entitlements (user_id);
alter table centsy_billing.entitlements enable row level security;

-- Server switches: one row.
create table centsy_billing.settings (
  id boolean primary key default true check (id),
  enforce_cloud boolean not null default false
);
insert into centsy_billing.settings default values;
alter table centsy_billing.settings enable row level security;

revoke all on all tables in schema centsy_billing from public, anon, authenticated;

-- When [who]'s Pro subscription ends (null when there is none at [at]),
-- and whether they own lifetime Pro.
create function centsy_billing.state(who uuid, at timestamptz)
returns table (pro_until timestamptz, lifetime boolean)
language sql stable security definer set search_path = '' as $$
  select
    (select max(coalesce(e.grace_until, e.expires_at))
       from centsy_billing.entitlements e
      where e.user_id = who and e.tier = 'pro' and e.revoked_at is null
        and coalesce(e.grace_until, e.expires_at) > at),
    exists (select 1 from centsy_billing.entitlements e
             where e.user_id = who and e.tier = 'lifetime'
               and e.revoked_at is null)
$$;

-- Whether the signed-in user may use the cloud now: always while the gate
-- is off, otherwise only with an active Pro subscription (lifetime is
-- local only, decision D-3). Used by the storage insert policy.
create function centsy_billing.cloud_allowed() returns boolean
language sql stable security definer set search_path = '' as $$
  select not (select s.enforce_cloud from centsy_billing.settings s)
      or (select s.pro_until is not null
            from centsy_billing.state((select auth.uid()), now()) s)
$$;

-- Raises `not_entitled` when the signed-in user may not use the cloud.
-- Signed out, it says nothing: the function it guards refuses that.
create function centsy_billing.require_cloud() returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if (select auth.uid()) is not null and not centsy_billing.cloud_allowed() then
    raise exception 'not_entitled' using errcode = 'P0001',
      hint = 'Sync and cloud backup need Centsy Pro.';
  end if;
end $$;

revoke all on all functions in schema centsy_billing from public, anon, authenticated;
grant usage on schema centsy_billing to authenticated;
grant execute on function centsy_billing.cloud_allowed() to authenticated;

-- The claims the `entitlement` Edge Function signs (ADR-056), for the
-- signed-in user only. Times are Unix seconds.
--
--   v              1
--   sub            the user id: the app trusts a token only for that user
--   iat            when it was made
--   refresh_after  when the app should ask again (one day)
--   tiers          what the user has, each with the time the app stops
--                  trusting it offline: Pro until the paid period ends or
--                  a week from now, whichever is first, plus 14 days of
--                  offline grace (FREEMIUM section 6); lifetime never
--                  (until null). Empty for Free.
create function public.entitlement_claims() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  at timestamptz := now();
  st record;
  tiers jsonb := '[]'::jsonb;
begin
  if me is null then
    raise exception 'sign in to check your plan' using errcode = '28000';
  end if;
  select * into st from centsy_billing.state(me, at);
  if st.pro_until is not null then
    tiers := tiers || jsonb_build_object(
      'tier', 'pro',
      'until', floor(extract(epoch from
        least(st.pro_until, at + interval '7 days') + interval '14 days'))::bigint);
  end if;
  if st.lifetime then
    tiers := tiers || jsonb_build_object('tier', 'lifetime', 'until', null);
  end if;
  return jsonb_build_object(
    'v', 1,
    'sub', me,
    'iat', floor(extract(epoch from at))::bigint,
    'refresh_after', floor(extract(epoch from at + interval '1 day'))::bigint,
    'tiers', tiers);
end $$;
revoke all on function public.entitlement_claims() from public, anon;
grant execute on function public.entitlement_claims() to authenticated;

-- The gate on sync. The functions move to centsy_sync unchanged, under the
-- same names (their bodies qualify parameters with them). The API does
-- not serve that schema and the client roles cannot use it. The public
-- names check the plan first, so nothing is read or written for an
-- account without the cloud.
alter function public.sync_push(uuid, integer, jsonb) set schema centsy_sync;
alter function public.sync_pull(bigint, integer) set schema centsy_sync;
alter function public.sync_digest(jsonb) set schema centsy_sync;
revoke all on function centsy_sync.sync_push(uuid, integer, jsonb) from public, anon, authenticated;
revoke all on function centsy_sync.sync_pull(bigint, integer) from public, anon, authenticated;
revoke all on function centsy_sync.sync_digest(jsonb) from public, anon, authenticated;

create function public.sync_push(
  device_id uuid, schema_version integer, changes jsonb
) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform centsy_billing.require_cloud();
  return centsy_sync.sync_push(device_id, schema_version, changes);
end $$;

create function public.sync_pull(since bigint default 0, page_size integer default 500)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform centsy_billing.require_cloud();
  return centsy_sync.sync_pull(since, page_size);
end $$;

create function public.sync_digest(exclude jsonb default '[]'::jsonb)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform centsy_billing.require_cloud();
  return centsy_sync.sync_digest(exclude);
end $$;

revoke all on function public.sync_push(uuid, integer, jsonb) from public, anon;
revoke all on function public.sync_pull(bigint, integer) from public, anon;
revoke all on function public.sync_digest(jsonb) from public, anon;
grant execute on function public.sync_push(uuid, integer, jsonb) to authenticated;
grant execute on function public.sync_pull(bigint, integer) to authenticated;
grant execute on function public.sync_digest(jsonb) to authenticated;

-- The gate on cloud backup uploads. Listing, downloading and deleting the
-- account's backups stay open: they are the user's own data (FREEMIUM
-- section 3).
drop policy "centsy backups: add own" on storage.objects;
create policy "centsy backups: add own"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'backups'
  and name ~ ('^' || (select auth.uid())::text
              || '/centsy-backup-[0-9]{8}-[0-9]{6}\.centsy$')
  and centsy_storage.backup_count() < 30
  and centsy_storage.account_exists()
  and centsy_billing.cloud_allowed()
);
