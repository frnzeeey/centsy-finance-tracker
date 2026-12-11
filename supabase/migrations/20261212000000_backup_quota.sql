-- Cloud backup storage quota (D-FI-8, ADR-069,
-- FINANCIAL_INTELLIGENCE_GAP_ANALYSIS section 6.4 Q-1).
--
-- The free plan's 1 GB of Storage is shared by every user's cloud
-- backups, and the backend stays on the free plan. Up to now an account
-- could hold 30 backups of up to 50 MiB, so a handful of accounts could
-- fill it. From here an upload is refused unless:
--
-- * the account holds fewer than 5 backups (the app keeps 3: 2 daily and
--   1 weekly; one more while uploading, one spare for a failed delete);
-- * the account's backups add up to less than 100 MiB (the app keeps the
--   new backup plus older ones only while they fit, so the most an account
--   can reach is under 100 MiB plus one 50 MiB file);
-- * all backups together add up to less than 800 MiB, which leaves room
--   under 1 GiB for the last uploads in flight. Past that, new backups wait
--   and the existing ones stay listed, restorable and deletable.
--
-- The sizes are Storage's own (metadata->>'size' of finished uploads).
-- public.backup_quota() tells the app which limit refused an upload, as
-- the policy can only refuse.

create function centsy_storage.backup_bytes() returns bigint
language sql stable security definer set search_path = '' as $$
  select coalesce(sum((metadata->>'size')::bigint), 0)::bigint
  from storage.objects
  where bucket_id = 'backups'
    and (storage.foldername(name))[1] = (select auth.uid())::text
$$;

-- All accounts together; reveals one total, never anyone's files.
create function centsy_storage.bucket_bytes() returns bigint
language sql stable security definer set search_path = '' as $$
  select coalesce(sum((metadata->>'size')::bigint), 0)::bigint
  from storage.objects
  where bucket_id = 'backups'
$$;

-- The limits, in one place for the policy and backup_quota().
create function centsy_storage.limits(
  out max_backups integer, out max_bytes bigint, out server_max_bytes bigint)
language sql immutable set search_path = '' as $$
  select 5, 104857600::bigint, 838860800::bigint
$$;

-- Null when the signed-in user may add a backup now as far as space goes,
-- otherwise why not: 'count', 'bytes' or 'server_full'.
create function centsy_storage.space_refusal() returns text
language sql stable security definer set search_path = '' as $$
  select case
    when centsy_storage.backup_count() >= l.max_backups then 'count'
    when centsy_storage.backup_bytes() >= l.max_bytes then 'bytes'
    when centsy_storage.bucket_bytes() >= l.server_max_bytes then 'server_full'
  end
  from centsy_storage.limits() l
$$;

revoke all on function centsy_storage.backup_bytes() from public, anon;
revoke all on function centsy_storage.bucket_bytes() from public, anon;
revoke all on function centsy_storage.limits() from public, anon;
revoke all on function centsy_storage.space_refusal() from public, anon;
grant execute on function centsy_storage.space_refusal() to authenticated;

drop policy "centsy backups: add own" on storage.objects;
create policy "centsy backups: add own"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'backups'
  and name ~ ('^' || (select auth.uid())::text
              || '/centsy-backup-[0-9]{8}-[0-9]{6}\.centsy$')
  and centsy_storage.space_refusal() is null
  and centsy_storage.account_exists()
  and centsy_billing.cloud_allowed()
);

-- The signed-in user's backup space and whether an upload would be
-- accepted now, for the app to explain a refused upload:
--
--   backups, bytes          what the account holds
--   max_backups, max_bytes  the account's limits
--   refusal                 null, 'count', 'bytes', 'server_full' or
--                           'not_included' (the plan has no cloud backup)
create function public.backup_quota() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  l record;
begin
  if (select auth.uid()) is null then
    raise exception 'sign in to see backup space' using errcode = '28000';
  end if;
  select * into l from centsy_storage.limits();
  return jsonb_build_object(
    'backups', centsy_storage.backup_count(),
    'bytes', centsy_storage.backup_bytes(),
    'max_backups', l.max_backups,
    'max_bytes', l.max_bytes,
    'refusal', case
      when not centsy_billing.cloud_allowed() then 'not_included'
      else centsy_storage.space_refusal()
    end);
end $$;
revoke all on function public.backup_quota() from public, anon;
grant execute on function public.backup_quota() to authenticated;
