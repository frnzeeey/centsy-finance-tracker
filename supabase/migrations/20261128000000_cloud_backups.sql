-- Centsy cloud backups (M5.6, ADR-051).
--
-- A cloud backup is the same `.centsy` file as a local backup
-- (SECURITY_REQUIREMENTS section 4), encrypted on the device with the
-- user's cloud backup passphrase before it is uploaded: the server stores
-- bytes it cannot read. Each user has a folder named after their user id
-- in the private `backups` bucket:
--
--   backups/<user id>/centsy-backup-YYYYMMDD-HHMMSS.centsy   (UTC)
--
-- The app keeps 7 daily and 4 weekly backups and deletes the rest itself
-- (CLOUD_SYNC_ARCHITECTURE section 9). The server only bounds what a
-- client can store: 50 MiB per file, 30 files per user, its own folder
-- only, names in the format above, and no overwriting (there is no update
-- policy, so an upload never replaces an existing backup).

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('backups', 'backups', false, 52428800, array['application/octet-stream']);

-- A schema the API does not serve, for the policy helper below only (the
-- sync tables stay in centsy_sync, which the client roles cannot use).
create schema centsy_storage;
revoke all on schema centsy_storage from public, anon;

-- How many backups the signed-in user has (only ever their own). Security
-- definer so the insert policy can count without reading storage.objects
-- through its own policies.
create function centsy_storage.backup_count() returns integer
language sql stable security definer set search_path = '' as $$
  select count(*)::integer from storage.objects
  where bucket_id = 'backups'
    and (storage.foldername(name))[1] = (select auth.uid())::text
$$;
revoke all on function centsy_storage.backup_count() from public, anon;
grant usage on schema centsy_storage to authenticated;
grant execute on function centsy_storage.backup_count() to authenticated;

create policy "centsy backups: read own"
on storage.objects for select to authenticated
using (
  bucket_id = 'backups'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy "centsy backups: add own"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'backups'
  and name ~ ('^' || (select auth.uid())::text
              || '/centsy-backup-[0-9]{8}-[0-9]{6}\.centsy$')
  and centsy_storage.backup_count() < 30
);

create policy "centsy backups: delete own"
on storage.objects for delete to authenticated
using (
  bucket_id = 'backups'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
