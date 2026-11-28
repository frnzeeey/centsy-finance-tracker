-- Centsy account deletion (M5.7, ADR-052, ACCOUNT_AND_AUTHENTICATION
-- section 6).
--
-- Deleting the account deletes everything the server holds for it, at
-- once:
--
-- * the auth user (its identities, sessions and refresh tokens cascade,
--   so every device's sign-in ends at its next refresh);
-- * its sync data (centsy_sync.user_state, records and processed_changes
--   reference auth.users on delete cascade, M5.2);
-- * its cloud backups. Storage objects are not tied to the auth user, and
--   Storage refuses deleting them with SQL (the files would stay behind),
--   so the app deletes them through the Storage API with the user's own
--   token first, and public.delete_account() refuses while any remain.
--
-- The function runs as its owner but only ever for the caller
-- (auth.uid()): no service key is involved, in the app or anywhere else.

-- Whether the caller's auth user still exists. Locks the row against
-- deletion until the caller's transaction ends (FOR KEY SHARE, the lock a
-- foreign key takes), so an upload either finishes before
-- delete_account() checks for backups or is refused after it. Volatile:
-- it takes a lock.
create function centsy_storage.account_exists() returns boolean
language sql volatile security definer set search_path = '' as $$
  select exists (
    select 1 from auth.users where id = (select auth.uid()) for key share)
$$;
revoke all on function centsy_storage.account_exists() from public, anon;
grant execute on function centsy_storage.account_exists() to authenticated;

-- A device whose access token outlives the account (up to an hour) cannot
-- add a backup any more.
drop policy "centsy backups: add own" on storage.objects;
create policy "centsy backups: add own"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'backups'
  and name ~ ('^' || (select auth.uid())::text
              || '/centsy-backup-[0-9]{8}-[0-9]{6}\.centsy$')
  and centsy_storage.backup_count() < 30
  and centsy_storage.account_exists()
);

-- Deletes the caller's account and its sync data. Refuses with
-- `backups_remain` (SQLSTATE 55000) while the account still has cloud
-- backups: the app deletes them first and calls again. Calling it for an
-- account that is already gone (a retry whose first answer was lost)
-- succeeds and does nothing.
create function public.delete_account() returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'sign in to delete your account' using errcode = '28000';
  end if;

  -- Waits for a push or an upload in flight (they hold a key share on the
  -- row) and keeps new ones out until this transaction ends.
  perform 1 from auth.users where id = me for update;
  if not found then
    return jsonb_build_object('deleted', false);
  end if;

  if exists (
    select 1 from storage.objects
    where bucket_id = 'backups'
      and (storage.foldername(name))[1] = me::text
  ) then
    raise exception 'backups_remain' using errcode = '55000',
      hint = 'Delete the account''s cloud backups through Storage first.';
  end if;

  delete from auth.users where id = me;
  return jsonb_build_object('deleted', true);
end
$$;
revoke all on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
