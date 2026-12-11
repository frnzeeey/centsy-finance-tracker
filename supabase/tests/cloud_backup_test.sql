-- Cloud backups (M5.6, ADR-051): the private bucket and the policies that
-- keep every user in their own folder, with the backup name format, no
-- overwriting and at most 30 backups. The Storage API applies the same
-- policies with the caller's token (test/cloud/cloud_backup_live_test.dart).
-- Run with: npx supabase test db   (needs `npx supabase start`)
begin;
-- As postgres, here and after each switch below: the hosted test login
-- (supabase test db --remote) is a member that does not inherit its rights,
-- and "reset role" would return to it. Locally the session is postgres
-- already (M7.6).
set local role postgres;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select no_plan();

insert into auth.users (id, email, aud, role) values
  ('00000000-0000-4000-8000-00000000000a', 'ana@example.com', 'authenticated', 'authenticated'),
  ('00000000-0000-4000-8000-00000000000b', 'ben@example.com', 'authenticated', 'authenticated');

-- Storage refuses deletes outside its API unless this is set; the policies
-- are what is tested here.
set local storage.allow_delete_query = 'true';

create function pg_temp.act_as(who text) returns void language sql as $$
  select set_config('request.jwt.claims', case who
    when 'ana' then '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}'
    when 'ben' then '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}'
    else '' end, true)
$$;

-- Rows the caller could delete or rename (row-level security applies).
create function pg_temp.deleted(pattern text) returns int
language plpgsql as $$
declare n int;
begin
  delete from storage.objects where name like pattern;
  get diagnostics n = row_count;
  return n;
end $$;
create function pg_temp.renamed(pattern text, to_name text) returns int
language plpgsql as $$
declare n int;
begin
  update storage.objects set name = to_name where name like pattern;
  get diagnostics n = row_count;
  return n;
end $$;

\set ana '''00000000-0000-4000-8000-00000000000a'''
\set ben '''00000000-0000-4000-8000-00000000000b'''

------------------------------------------------------------------ bucket
select ok(
  (select not public from storage.buckets where id = 'backups'),
  'the backups bucket is private');
select is(
  (select file_size_limit from storage.buckets where id = 'backups'),
  52428800::bigint, 'a backup is at most 50 MiB');
select is(
  (select allowed_mime_types from storage.buckets where id = 'backups'),
  array['application/octet-stream'], 'only plain bytes are accepted');
select ok(
  not exists (select 1 from pg_policies where tablename = 'objects'
              and policyname like 'centsy backups%' and cmd = 'UPDATE'),
  'there is no update policy: an upload never replaces a backup');
select ok(
  not has_function_privilege('anon', 'centsy_storage.backup_count()', 'execute'),
  'anon cannot call the policy helper');
select ok(
  not has_schema_privilege('authenticated', 'centsy_sync', 'usage'),
  'the sync schema stays closed to the client roles');

------------------------------------------------------------------ as ana
set local role authenticated;
select pg_temp.act_as('ana');

select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261128-093015.centsy') $$, :ana),
  'ana adds a backup to her folder');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261128-093015.centsy') $$, :ben),
  '42501', null, 'ana cannot add to ben''s folder');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/notes.txt') $$, :ana),
  '42501', null, 'only backup names are accepted');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/sub/centsy-backup-20261128-093015.centsy') $$, :ana),
  '42501', null, 'no subfolders');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261128-093015.centsy') $$, :ana),
  '23505', null, 'the same name cannot be added twice');
select is(
  (select count(*)::int from storage.objects where bucket_id = 'backups'),
  1, 'ana sees her own backup');

------------------------------------------------------------------ as ben
select pg_temp.act_as('ben');
select is(
  (select count(*)::int from storage.objects where bucket_id = 'backups'),
  0, 'ben does not see ana''s backups');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261128-100000.centsy') $$, :ben),
  'ben adds his own');
select is(pg_temp.deleted(:ana || '/%'), 0,
  'ben cannot delete ana''s backups');
select is(
  pg_temp.renamed(:ben || '/%', :ben || '/centsy-backup-20261128-110000.centsy'),
  0,
  'ben cannot rename or replace his own either');

------------------------------------------------------------------ the limit
select pg_temp.act_as('ana');
-- She has 1; 29 more reach the limit of 30.
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name)
    select 'backups', format('%s/centsy-backup-202611%%s-000000.centsy',
                             lpad(d::text, 2, '0'))
    from generate_series(1, 29) d $$, :ana),
  '30 backups are accepted');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261130-120000.centsy') $$, :ana),
  '42501', null, 'the 31st is refused');
select is(pg_temp.deleted(:ana || '/%'), 30, 'ana deletes her own backups');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261130-120000.centsy') $$, :ana),
  'after deleting, she can add again');

------------------------------------------------------------------ signed out
set local role postgres;
set local role anon;
select pg_temp.act_as('nobody');
select is(
  (select count(*)::int from storage.objects where bucket_id = 'backups'),
  0, 'signed out, nothing is visible');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261128-120000.centsy') $$, :ana),
  '42501', null, 'signed out, nothing can be added');

select * from finish();
rollback;
