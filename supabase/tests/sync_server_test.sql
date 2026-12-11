-- Sync server (M5.2, ADR-044): push, pull, versions, idempotency, L1,
-- isolation between users, privileges and housekeeping.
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

-- Helpers (dropped with the rollback).
create function pg_temp.act_as(who text) returns void language sql as $$
  select set_config('request.jwt.claims', case who
    when 'ana' then '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}'
    when 'ben' then '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}'
    else '' end, true)
$$;

-- A two-entry PHP transaction: [a] on an account, [b] on a category.
create function pg_temp.txn(id text, a numeric, b numeric) returns jsonb
language sql as $$
  select jsonb_build_object('id', id, 'type', 'expense', 'entries', jsonb_build_array(
    jsonb_build_object('account_id', 'acc', 'amount_minor', a, 'currency_code', 'PHP'),
    jsonb_build_object('category_id', 'cat', 'amount_minor', b, 'currency_code', 'PHP')))
$$;

create function pg_temp.change(
  cid text, entity text, id text, op text, base bigint, payload jsonb
) returns jsonb language sql as $$
  select jsonb_build_object('change_id', cid, 'entity', entity, 'id', id,
    'op', op, 'base_server_version', base, 'payload', payload,
    'hlc', '1764201600000:0:d1')
$$;

-- Push [changes] from device d1 and return the first result.
create function pg_temp.push1(change jsonb) returns jsonb language sql as $$
  select public.sync_push('00000000-0000-4000-8000-0000000000d1', 9,
    jsonb_build_array(change)) -> 'results' -> 0
$$;

-- Ids: t1/t2/t3 transactions, a1 an account, c* change ids.
\set t1 '''01900000-0000-7000-8000-000000000001'''
\set t2 '''01900000-0000-7000-8000-000000000002'''
\set t3 '''01900000-0000-7000-8000-000000000003'''
\set a1 '''01900000-0000-7000-8000-0000000000a1'''

------------------------------------------------------------------ setup
select ok(
  (select bool_and(relrowsecurity) from pg_class
   where relnamespace = 'centsy_sync'::regnamespace and relkind = 'r'),
  'row-level security is on for every sync table');

------------------------------------------------------------------ signed out
select pg_temp.act_as('nobody');
select throws_ok(
  $$ select public.sync_push('00000000-0000-4000-8000-0000000000d1', 9, '[]') $$,
  '28000', 'sign in to sync', 'push needs a signed-in user');
select throws_ok(
  $$ select public.sync_pull(0, 10) $$,
  '28000', 'sign in to sync', 'pull needs a signed-in user');

------------------------------------------------------------------ create, pull
select pg_temp.act_as('ana');
select is(
  public.sync_pull(0, 10),
  '{"changes": [], "has_more": false, "next_cursor": 0, "resync_required": false, "pruned_through": 0}'::jsonb,
  'a new user pulls nothing');

select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c1',
    'transaction', :t1, 'upsert', null, pg_temp.txn(:t1, -15000, 15000))),
  '{"change_id": "00000000-0000-7000-8000-0000000000c1", "status": "applied", "server_version": 1}'::jsonb,
  'a new record is applied as version 1');

select is(
  (select jsonb_build_object('n', jsonb_array_length(p -> 'changes'),
     'next', p -> 'next_cursor', 'more', p -> 'has_more',
     'op', p -> 'changes' -> 0 -> 'op', 'entity', p -> 'changes' -> 0 -> 'entity',
     'v', p -> 'changes' -> 0 -> 'server_version',
     'schema', p -> 'changes' -> 0 -> 'schema_version',
     'device', p -> 'changes' -> 0 -> 'device_id',
     'payload_ok', p -> 'changes' -> 0 -> 'payload' = pg_temp.txn(:t1, -15000, 15000))
   from public.sync_pull(0, 10) p),
  '{"n": 1, "next": 1, "more": false, "op": "upsert", "entity": "transaction", "v": 1,
    "schema": 9, "device": "00000000-0000-4000-8000-0000000000d1", "payload_ok": true}'::jsonb,
  'pull returns it with its payload, version, schema and device');

select is(public.sync_pull(1, 10) -> 'changes', '[]'::jsonb,
  'nothing after the latest version');

------------------------------------------------------------------ versions
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c2',
    'transaction', :t1, 'upsert', 1, pg_temp.txn(:t1, -20000, 20000))) ->> 'status',
  'applied', 'an edit made from the current version is applied');

select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c3',
    'transaction', :t1, 'upsert', 1, pg_temp.txn(:t1, -30000, 30000))),
  jsonb_build_object('change_id', '00000000-0000-7000-8000-0000000000c3',
    'status', 'conflict', 'server_version', 2, 'server_deleted', false,
    'server_hlc', '1764201600000:0:d1',
    'server_payload', pg_temp.txn(:t1, -20000, 20000)),
  'an edit made from an older version is a conflict and gets the server copy');
select is(
  (select payload from centsy_sync.records where id = :t1::uuid),
  pg_temp.txn(:t1, -20000, 20000), 'the server keeps its own version');

select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c4',
    'transaction', :t1, 'upsert', null, pg_temp.txn(:t1, -1, 1))) ->> 'status',
  'conflict', 'creating a record that already exists is a conflict');

select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c5',
    'transaction', :t2, 'upsert', 7, pg_temp.txn(:t2, -1, 1))),
  '{"change_id": "00000000-0000-7000-8000-0000000000c5", "status": "conflict",
    "server_version": null, "server_deleted": null, "server_hlc": null,
    "server_payload": null}'::jsonb,
  'editing a record the server does not have is a conflict');

------------------------------------------------------------------ idempotency
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c2',
    'transaction', :t1, 'upsert', 1, pg_temp.txn(:t1, -20000, 20000))),
  '{"change_id": "00000000-0000-7000-8000-0000000000c2", "status": "duplicate",
    "first_status": "applied", "server_version": 2}'::jsonb,
  'a retried change is a duplicate with its first answer');
select is(
  (select last_version from centsy_sync.user_state
   where user_id = '00000000-0000-4000-8000-00000000000a'),
  2::bigint, 'and is not applied again');
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c3',
    'transaction', :t1, 'upsert', 2, pg_temp.txn(:t1, -1, 1))) -> 'first_status',
  '"conflict"'::jsonb, 'a retried conflict repeats the conflict');

select is(
  public.sync_push('00000000-0000-4000-8000-0000000000d1', 9, jsonb_build_array(
    pg_temp.change('00000000-0000-7000-8000-0000000000c6', 'account', :a1,
      'upsert', null, jsonb_build_object('id', :a1, 'name', 'Wallet')),
    pg_temp.change('00000000-0000-7000-8000-0000000000c7', 'account', :a1,
      'upsert', 3, jsonb_build_object('id', :a1, 'name', 'Cash')))),
  '{"results": [
    {"change_id": "00000000-0000-7000-8000-0000000000c6", "status": "applied", "server_version": 3},
    {"change_id": "00000000-0000-7000-8000-0000000000c7", "status": "applied", "server_version": 4}]}'::jsonb,
  'changes in one push are applied in order');

------------------------------------------------------------------ L1 and shape
create function pg_temp.reason(entity text, id text, op text, base bigint, payload jsonb)
returns text language sql as $$
  select pg_temp.push1(pg_temp.change(gen_random_uuid()::text, entity, id, op,
    base, payload)) ->> 'reason'
$$;

select is(pg_temp.reason('transaction', :t3, 'upsert', null, pg_temp.txn(:t3, -100, 99)),
  'unbalanced', 'a transaction that does not balance is rejected');
select is(pg_temp.reason('transaction', :t3, 'upsert', null, jsonb_build_object(
    'id', :t3, 'entries', jsonb_build_array(
      jsonb_build_object('amount_minor', 100, 'currency_code', 'PHP'),
      jsonb_build_object('amount_minor', -100, 'currency_code', 'USD')))),
  'unbalanced', 'it must balance in each currency, not just in total');
select is(pg_temp.reason('transaction', :t3, 'upsert', null, pg_temp.txn(:t3, -1.5, 1.5)),
  'entry_invalid', 'amounts must be whole minor units');
select is(pg_temp.reason('transaction', :t3, 'upsert', null, pg_temp.txn(:t3, 0, 0)),
  'entry_invalid', 'amounts must not be zero');
select is(pg_temp.reason('transaction', :t3, 'upsert', null,
    pg_temp.txn(:t3, -9223372036854775809, 9223372036854775809)),
  'entry_invalid', 'amounts must fit in 64 bits');
select is(pg_temp.reason('transaction', :t3, 'upsert', null, jsonb_build_object(
    'id', :t3, 'entries', jsonb_build_array(
      jsonb_build_object('amount_minor', '100', 'currency_code', 'PHP'),
      jsonb_build_object('amount_minor', -100, 'currency_code', 'PHP')))),
  'entry_invalid', 'amounts must be numbers, not text');
select is(pg_temp.reason('transaction', :t3, 'upsert', null, jsonb_build_object(
    'id', :t3, 'entries', jsonb_build_array(
      jsonb_build_object('amount_minor', 100, 'currency_code', 'php'),
      jsonb_build_object('amount_minor', -100, 'currency_code', 'php')))),
  'entry_invalid', 'currency codes are three capital letters');
select is(pg_temp.reason('transaction', :t3, 'upsert', null, jsonb_build_object(
    'id', :t3, 'entries', jsonb_build_array('x', 'y'))),
  'entry_invalid', 'entries are objects');
select is(pg_temp.reason('transaction', :t3, 'upsert', null, jsonb_build_object(
    'id', :t3, 'entries', jsonb_build_array(
      jsonb_build_object('amount_minor', 100, 'currency_code', 'PHP')))),
  'entries_too_few', 'a transaction has at least two entries');
select is(pg_temp.reason('transaction', :t3, 'upsert', null, jsonb_build_object('id', :t3)),
  'entries_missing', 'a transaction has entries');
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c8',
    'transaction', :t3, 'upsert', null, jsonb_build_object(
      'id', :t3, 'entries', jsonb_build_array(
        jsonb_build_object('amount_minor', 5000, 'currency_code', 'USD'),
        jsonb_build_object('amount_minor', -5000, 'currency_code', 'USD'),
        jsonb_build_object('amount_minor', -280000, 'currency_code', 'PHP'),
        jsonb_build_object('amount_minor', 280000, 'currency_code', 'PHP'))))) ->> 'status',
  'applied', 'a transaction balanced in each of two currencies is applied');

select is(pg_temp.reason('ledger_entry', :t3, 'upsert', null, jsonb_build_object('id', :t3)),
  'entity_unknown', 'only listed aggregates sync');
select is(pg_temp.reason('account', 'not-a-uuid', 'upsert', null, jsonb_build_object('id', 'not-a-uuid')),
  'id_invalid', 'ids are UUIDs');
select is(pg_temp.reason('account', :a1, 'replace', 4, jsonb_build_object('id', :a1)),
  'op_invalid', 'the operation is upsert or delete');
select is(pg_temp.push1(jsonb_build_object('change_id', gen_random_uuid(), 'entity', 'account',
    'id', :a1, 'op', 'upsert', 'base_server_version', 0, 'payload', jsonb_build_object('id', :a1),
    'hlc', 'h')) ->> 'reason', 'base_invalid', 'versions start at 1');
select is(pg_temp.push1(jsonb_build_object('change_id', gen_random_uuid(), 'entity', 'account',
    'id', :a1, 'op', 'upsert', 'base_server_version', '4', 'payload', jsonb_build_object('id', :a1),
    'hlc', 'h')) ->> 'reason', 'base_invalid', 'versions are numbers');
select is(pg_temp.push1(jsonb_build_object('change_id', gen_random_uuid(), 'entity', 'account',
    'id', :a1, 'op', 'upsert', 'base_server_version', 4.5, 'payload', jsonb_build_object('id', :a1),
    'hlc', 'h')) ->> 'reason', 'base_invalid', 'versions are whole numbers');
select is(pg_temp.push1(jsonb_build_object('change_id', gen_random_uuid(), 'entity', 'account',
    'id', :a1, 'op', 'upsert', 'base_server_version', 4, 'payload', jsonb_build_object('id', :a1),
    'hlc', repeat('h', 65))) ->> 'reason', 'hlc_invalid', 'clocks are at most 64 characters');
select is(pg_temp.reason('account', :a1, 'upsert', 4, '[1]'),
  'payload_invalid', 'an upsert carries an object');
select is(pg_temp.reason('account', :a1, 'upsert', 4, jsonb_build_object('id', :a1,
    'notes', repeat('x', 65536))),
  'payload_too_large', 'a record is at most 64 KiB');
select is(pg_temp.reason('account', :a1, 'upsert', 4, jsonb_build_object('id', :t1)),
  'payload_id_mismatch', 'the payload is the record it claims to be');
select is(pg_temp.reason('account', :a1, 'upsert', 4, jsonb_build_object('name', 'Cash')),
  'payload_id_mismatch', 'the payload names its id');
select is(pg_temp.push1('{"change_id": "nope"}') ,
  '{"change_id": "nope", "status": "rejected", "reason": "change_invalid"}'::jsonb,
  'a change without a valid id is rejected');
select is(pg_temp.push1('[1]'),
  '{"change_id": null, "status": "rejected", "reason": "change_invalid"}'::jsonb,
  'a change that is not an object is rejected');

select is(
  (select last_version from centsy_sync.user_state
   where user_id = '00000000-0000-4000-8000-00000000000a'),
  5::bigint, 'rejected changes store nothing and use no version');

select pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c9',
  'transaction', :t2, 'upsert', null, pg_temp.txn(:t2, 1, 2)));
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c9',
    'transaction', :t2, 'upsert', null, pg_temp.txn(:t2, -1, 1))),
  '{"change_id": "00000000-0000-7000-8000-0000000000c9", "status": "duplicate",
    "first_status": "rejected", "reason": "unbalanced"}'::jsonb,
  'a retried rejected change repeats the rejection');

select throws_ok(
  $$ select public.sync_push('00000000-0000-4000-8000-0000000000d1', 9,
       (select jsonb_agg(pg_temp.change(gen_random_uuid()::text, 'account',
          gen_random_uuid()::text, 'delete', null, null))
        from generate_series(1, 201))) $$,
  '54000', 'at most 200 changes per push', 'a push holds at most 200 changes');
select throws_ok(
  $$ select public.sync_push(null, 9, '[]') $$,
  '22023', 'device_id is required', 'a push names its device');
select throws_ok(
  $$ select public.sync_push('00000000-0000-4000-8000-0000000000d1', 0, '[]') $$,
  '22023', 'schema_version must be 1 or more', 'a push names its schema');
select throws_ok(
  $$ select public.sync_push('00000000-0000-4000-8000-0000000000d1', 9, '{}') $$,
  '22023', 'changes must be a list', 'changes are a list');
select throws_ok(
  $$ select public.sync_pull(-1, 10) $$,
  '22023', 'since must be 0 or more', 'the cursor is not negative');

------------------------------------------------------------------ delete, restore
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000d0',
    'transaction', :t1, 'delete', 2, null)),
  '{"change_id": "00000000-0000-7000-8000-0000000000d0", "status": "applied", "server_version": 6}'::jsonb,
  'a delete from the current version is applied');
select is(
  (select jsonb_build_object('deleted', deleted, 'payload', payload)
   from centsy_sync.records where id = :t1::uuid),
  '{"deleted": true, "payload": null}'::jsonb,
  'a delete removes the data from the server');
select is(
  (select c from jsonb_array_elements(public.sync_pull(5, 10) -> 'changes') c
   where c ->> 'id' = :t1) - 'server_updated_at',
  jsonb_build_object('entity', 'transaction', 'id', :t1, 'op', 'delete',
    'server_version', 6, 'payload', null, 'schema_version', 9,
    'hlc', '1764201600000:0:d1', 'device_id', '00000000-0000-4000-8000-0000000000d1'),
  'pull reports the delete');
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000d2',
    'transaction', :t1, 'upsert', 6, pg_temp.txn(:t1, -20000, 20000))) ->> 'status',
  'applied', 'a deleted record can be restored from its tombstone version');
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000d3',
    'account', '01900000-0000-7000-8000-0000000000a9', 'delete', null, null)) ->> 'status',
  'applied', 'deleting a record the server never had leaves a tombstone');

------------------------------------------------------------------ pages
select is(
  (select jsonb_build_object('versions', jsonb_path_query_array(p, '$.changes[*].server_version'),
     'next', p -> 'next_cursor', 'more', p -> 'has_more') from public.sync_pull(0, 3) p),
  '{"versions": [4, 5, 7], "next": 7, "more": true}'::jsonb,
  'pages hold the latest version of each record, oldest first');
select is(
  (select jsonb_build_object('versions', jsonb_path_query_array(p, '$.changes[*].server_version'),
     'next', p -> 'next_cursor', 'more', p -> 'has_more') from public.sync_pull(5, 3) p),
  '{"versions": [7, 8], "next": 8, "more": false}'::jsonb,
  'the next page continues from the cursor');
select is(jsonb_array_length(public.sync_pull(0, 0) -> 'changes'), 1,
  'a page holds at least one change');
select is(jsonb_array_length(public.sync_pull(0, null) -> 'changes'), 4,
  'the page size defaults when not given');
select is(public.sync_pull(9, 10) -> 'resync_required', 'true'::jsonb,
  'a cursor ahead of the server must resync');

------------------------------------------------------------------ isolation
select pg_temp.act_as('ben');
select is(public.sync_pull(0, 10) -> 'changes', '[]'::jsonb,
  'another user sees none of it');
select is(
  pg_temp.push1(pg_temp.change('00000000-0000-7000-8000-0000000000c1',
    'transaction', :t1, 'upsert', null, pg_temp.txn(:t1, -1, 1))),
  '{"change_id": "00000000-0000-7000-8000-0000000000c1", "status": "applied", "server_version": 1}'::jsonb,
  'their change ids, record ids and versions are their own');
select pg_temp.act_as('ana');
select is(
  (select payload from centsy_sync.records
   where user_id = '00000000-0000-4000-8000-00000000000a' and id = :t1::uuid),
  pg_temp.txn(:t1, -20000, 20000), 'and cannot touch anyone else''s');

------------------------------------------------------------------ privileges
set local role authenticated;
select throws_ok($$ select * from centsy_sync.records $$, '42501', null,
  'the app cannot read the tables directly');
select throws_ok($$ select centsy_sync.prune() $$, '42501', null,
  'the app cannot run the housekeeping');
select lives_ok($$ select public.sync_pull(0, 1) $$,
  'a signed-in user can pull');
set local role postgres;
set local role anon;
select throws_ok(
  $$ select public.sync_push('00000000-0000-4000-8000-0000000000d1', 9, '[]') $$,
  '42501', null, 'anonymous callers cannot push');
select throws_ok($$ select public.sync_pull(0, 1) $$, '42501', null,
  'anonymous callers cannot pull');
set local role postgres;

------------------------------------------------------------------ housekeeping
update centsy_sync.records set server_updated_at = now() - interval '181 days'
where id = '01900000-0000-7000-8000-0000000000a9';
update centsy_sync.processed_changes set processed_at = now() - interval '31 days'
where change_id = '00000000-0000-7000-8000-0000000000c2';
select is(centsy_sync.prune(), 1, 'tombstones older than 180 days are dropped');
select ok(not exists (select 1 from centsy_sync.records
  where id = '01900000-0000-7000-8000-0000000000a9'), 'the tombstone is gone');
select ok(exists (select 1 from centsy_sync.records where id = :t1::uuid),
  'live records stay');
select ok(not exists (select 1 from centsy_sync.processed_changes
  where change_id = '00000000-0000-7000-8000-0000000000c2'),
  'answers older than 30 days are forgotten');
select is(public.sync_pull(7, 10) -> 'resync_required', 'true'::jsonb,
  'a device that had not seen the dropped tombstone must resync');
select is(public.sync_pull(8, 10) -> 'resync_required', 'false'::jsonb,
  'a device that had seen it carries on');
select is(public.sync_pull(0, 10) -> 'resync_required', 'false'::jsonb,
  'a new device can always start from 0');
select is(public.sync_pull(0, 10) -> 'pruned_through', '8'::jsonb,
  'a pull says the newest tombstone dropped (M5.8b)');
select is(
  (select count(*)::integer from cron.job where jobname = 'centsy-sync-prune'),
  1, 'the housekeeping runs daily');

------------------------------------------------------------------ account deletion
delete from auth.users where id = '00000000-0000-4000-8000-00000000000a';
select ok(
  not exists (select 1 from centsy_sync.records
              where user_id = '00000000-0000-4000-8000-00000000000a')
  and not exists (select 1 from centsy_sync.processed_changes
                  where user_id = '00000000-0000-4000-8000-00000000000a')
  and not exists (select 1 from centsy_sync.user_state
                  where user_id = '00000000-0000-4000-8000-00000000000a'),
  'deleting the account deletes everything synced');

select * from finish();
rollback;
