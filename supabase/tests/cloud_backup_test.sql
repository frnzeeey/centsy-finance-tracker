-- Cloud backups (M5.6, ADR-051): the private bucket and the policies that
-- keep every user in their own folder, with the backup name format, no
-- overwriting and the space limits (D-FI-8). The Storage API applies the same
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

------------------------------------------------------------------ the limits
-- D-FI-8 (ADR-069): at most 5 backups, under 100 MiB an account, under
-- 800 MiB all together. Sizes are Storage's metadata of finished uploads.
select pg_temp.act_as('ana');
-- She has 1; 4 more reach the limit of 5.
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name)
    select 'backups', format('%s/centsy-backup-202611%%s-000000.centsy',
                             lpad(d::text, 2, '0'))
    from generate_series(1, 4) d $$, :ana),
  '5 backups are accepted');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261130-120000.centsy') $$, :ana),
  '42501', null, 'the 6th is refused');
select is(public.backup_quota() ->> 'refusal', 'count',
  'backup_quota says the account holds too many');
select is(pg_temp.deleted(:ana || '/%'), 5, 'ana deletes her own backups');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261130-120000.centsy') $$, :ana),
  'after deleting, she can add again');

-- Bytes: two finished backups of 50 MiB reach the account's 100 MiB.
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name, metadata) values
    ('backups', '%s/centsy-backup-20261201-000000.centsy', '{"size": 52428800}'),
    ('backups', '%s/centsy-backup-20261202-000000.centsy', '{"size": 52428800}') $$,
    :ana, :ana),
  'backups under 100 MiB in all are accepted');
select is(
  public.backup_quota() - 'refusal',
  jsonb_build_object('backups', 3, 'bytes', 104857600,
                     'max_backups', 5, 'max_bytes', 104857600),
  'backup_quota counts the account''s backups and bytes');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261203-000000.centsy') $$, :ana),
  '42501', null, 'at 100 MiB another backup is refused');
select is(public.backup_quota() ->> 'refusal', 'bytes',
  'backup_quota says the account is out of space');
select is(pg_temp.deleted(:ana || '/centsy-backup-20261201-%'), 1,
  'ana deletes an old one');
select is(public.backup_quota() ->> 'refusal', null,
  'and has room again');

-- The whole bucket: ben's backups plus ana's reach 800 MiB.
set local role postgres;
insert into storage.objects (bucket_id, name, metadata)
select 'backups',
       format('%s/centsy-backup-202612%s-000000.centsy', :ben, lpad(d::text, 2, '0')),
       '{"size": 52428800}'
from generate_series(1, 4) d;
-- Other accounts, as many more as it takes (ana 50 MiB, ben 200 MiB, 12 others 600 MiB).
insert into storage.objects (bucket_id, name, metadata)
select 'backups',
       format('00000000-0000-4000-8000-%s/centsy-backup-20261201-000000.centsy',
              lpad(n::text, 12, '0')),
       '{"size": 52428800}'
from generate_series(100, 111) n;
set local role authenticated;
select pg_temp.act_as('ana');
select is(public.backup_quota() ->> 'refusal', 'server_full',
  'backup_quota says the server is out of space');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261203-000000.centsy') $$, :ana),
  '42501', null, 'with 800 MiB used in all, no one can add a backup');
select is(
  (select count(*)::int from storage.objects where bucket_id = 'backups'),
  2, 'she still sees only her own, and they stay');
set local role postgres;
delete from storage.objects where bucket_id = 'backups'
  and name like '00000000-0000-4000-8000-0000000001%';
set local role authenticated;
select pg_temp.act_as('ana');
select is(public.backup_quota() ->> 'refusal', null,
  'below 800 MiB again, uploads are accepted');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261203-000000.centsy') $$, :ana),
  'and she adds one');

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
