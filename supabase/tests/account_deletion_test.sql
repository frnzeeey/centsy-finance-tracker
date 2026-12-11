-- Account deletion (M5.7, ADR-052): public.delete_account() deletes only
-- the caller's auth user and, by cascade, their sync data; it refuses
-- while the account has cloud backups, and a deleted account can no
-- longer add one. The app's side, through the Storage API and the REST
-- API, is test/cloud/account_deletion_live_test.dart.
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

-- Storage refuses deletes outside its API unless this is set.
set local storage.allow_delete_query = 'true';

create function pg_temp.act_as(who text) returns void language sql as $$
  select set_config('request.jwt.claims', case who
    when 'ana' then '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}'
    when 'ben' then '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}'
    else '' end, true)
$$;

\set ana '''00000000-0000-4000-8000-00000000000a'''
\set ben '''00000000-0000-4000-8000-00000000000b'''

-- Both have synced something and have a backup.
set local role authenticated;
select pg_temp.act_as('ana');
select lives_ok(
  $$ select public.sync_push('00000000-0000-4000-8000-0000000000d1', 12,
       jsonb_build_array(jsonb_build_object(
         'change_id', '00000000-0000-4000-8000-0000000000c1',
         'entity', 'profile', 'id', '00000000-0000-4000-8000-0000000000f1',
         'op', 'upsert', 'base_server_version', null, 'hlc', '1764201600000:0:d1',
         'payload', jsonb_build_object('id', '00000000-0000-4000-8000-0000000000f1')))) $$,
  'ana syncs a record');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261128-093015.centsy') $$, :ana),
  'ana adds a backup');
select pg_temp.act_as('ben');
select lives_ok(
  $$ select public.sync_push('00000000-0000-4000-8000-0000000000d2', 12,
       jsonb_build_array(jsonb_build_object(
         'change_id', '00000000-0000-4000-8000-0000000000c2',
         'entity', 'profile', 'id', '00000000-0000-4000-8000-0000000000f2',
         'op', 'upsert', 'base_server_version', null, 'hlc', '1764201600000:0:d1',
         'payload', jsonb_build_object('id', '00000000-0000-4000-8000-0000000000f2')))) $$,
  'ben syncs a record');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261128-100000.centsy') $$, :ben),
  'ben adds a backup');

------------------------------------------------------------------ privileges
set local role postgres;
select ok(
  not has_function_privilege('anon', 'public.delete_account()', 'execute'),
  'anon cannot call delete_account');
select ok(
  has_function_privilege('authenticated', 'public.delete_account()', 'execute'),
  'a signed-in user can');
select ok(
  not has_function_privilege('anon', 'centsy_storage.account_exists()', 'execute'),
  'anon cannot call the policy helper');
select is(
  (select count(*)::int from centsy_sync.records where user_id in (:ana, :ben)),
  2, 'both have sync data');

------------------------------------------------------------------ refusals
set local role anon;
select pg_temp.act_as('nobody');
select throws_ok('select public.delete_account()', '42501', null,
  'signed out, it cannot be called');

set local role postgres;
set local role authenticated;
select pg_temp.act_as('nobody');
select throws_ok('select public.delete_account()', '28000', null,
  'without a user it is refused');

select pg_temp.act_as('ana');
select throws_ok('select public.delete_account()', '55000', 'backups_remain',
  'refused while ana still has a backup');
set local role postgres;
select is(
  (select count(*)::int from auth.users where id = :ana),
  1, 'and ana''s account is still there');

------------------------------------------------------------------ deleting
set local role authenticated;
select pg_temp.act_as('ana');
delete from storage.objects where bucket_id = 'backups'
  and name like :ana || '/%';
select is(
  public.delete_account(), '{"deleted": true}'::jsonb,
  'with her backups gone, ana deletes her account');

set local role postgres;
select is(
  (select count(*)::int from auth.users where id = :ana),
  0, 'her auth user is gone');
select is(
  (select count(*)::int from centsy_sync.records where user_id = :ana)
  + (select count(*)::int from centsy_sync.user_state where user_id = :ana)
  + (select count(*)::int from centsy_sync.processed_changes where user_id = :ana),
  0, 'and all her sync data with it');
select is(
  (select count(*)::int from auth.users where id = :ben),
  1, 'ben''s account is untouched');
select is(
  (select count(*)::int from centsy_sync.records where user_id = :ben),
  1, 'and his sync data');
select is(
  (select count(*)::int from storage.objects where bucket_id = 'backups'
   and name like :ben || '/%'),
  1, 'and his backup');

------------------------------------------------------------------ afterwards
set local role authenticated;
select pg_temp.act_as('ana');
select is(
  public.delete_account(), '{"deleted": false}'::jsonb,
  'calling again (a lost answer, retried) does nothing');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261129-093015.centsy') $$, :ana),
  '42501', null, 'a token that outlives the account cannot add a backup');
select pg_temp.act_as('ben');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261129-100000.centsy') $$, :ben),
  'ben still can');

select * from finish();
rollback;
