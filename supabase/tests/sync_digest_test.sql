-- Integrity digests (M5.8b, ADR-054): public.sync_digest(exclude).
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

create function pg_temp.act_as(who text) returns void language sql as $$
  select set_config('request.jwt.claims', case who
    when 'ana' then '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}'
    when 'ben' then '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}'
    else '' end, true)
$$;

-- A two-entry PHP transaction: [a] on account `acc`, [b] on a category.
create function pg_temp.txn(id text, a numeric, b numeric) returns jsonb
language sql as $$
  select jsonb_build_object('id', id, 'type', 'expense', 'entries', jsonb_build_array(
    jsonb_build_object('account_id', 'acc', 'amount_minor', a, 'currency_code', 'PHP'),
    jsonb_build_object('category_id', 'cat', 'amount_minor', b, 'currency_code', 'PHP')))
$$;

create function pg_temp.push1(
  cid text, entity text, id text, op text, base bigint, payload jsonb
) returns jsonb language sql as $$
  select public.sync_push('00000000-0000-4000-8000-0000000000d1', 12,
    jsonb_build_array(jsonb_build_object('change_id', cid, 'entity', entity,
      'id', id, 'op', op, 'base_server_version', base, 'payload', payload,
      'hlc', '1764201600000:0:d1'))) -> 'results' -> 0
$$;

\set t1 '''01900000-0000-7000-8000-000000000001'''
\set t2 '''01900000-0000-7000-8000-000000000002'''
\set t3 '''01900000-0000-7000-8000-000000000003'''
\set a1 '''01900000-0000-7000-8000-0000000000a1'''

------------------------------------------------------------------ signed out
select pg_temp.act_as('nobody');
select throws_ok($$ select public.sync_digest() $$, '28000', 'sign in to sync',
  'the digest needs a signed-in user');

------------------------------------------------------------------ empty
select pg_temp.act_as('ana');
select is(public.sync_digest(),
  '{"feed_version": 0, "pruned_through": 0, "entities": {}, "balances": []}'::jsonb,
  'a new user has an empty digest');

------------------------------------------------------------------ records
select pg_temp.push1('00000000-0000-7000-8000-0000000000c1', 'transaction', :t1,
  'upsert', null, pg_temp.txn(:t1, -15000, 15000));                -- v1
select pg_temp.push1('00000000-0000-7000-8000-0000000000c2', 'transaction', :t2,
  'upsert', null, pg_temp.txn(:t2, -500, 500));                    -- v2
select pg_temp.push1('00000000-0000-7000-8000-0000000000c3', 'account', :a1,
  'upsert', null, jsonb_build_object('id', :a1, 'name', 'Cash'));  -- v3
select pg_temp.push1('00000000-0000-7000-8000-0000000000c4', 'transaction', :t2,
  'upsert', 2, pg_temp.txn(:t2, -700, 700));                       -- v4
select pg_temp.push1('00000000-0000-7000-8000-0000000000c5', 'transaction', :t3,
  'upsert', null, pg_temp.txn(:t3, -99, 99));                      -- v5
select pg_temp.push1('00000000-0000-7000-8000-0000000000c6', 'transaction', :t3,
  'delete', 5, null);                                              -- v6

-- md5 of 'id:version' by id, joined by commas: the same as the app's
-- DigestPart.of (test/features/sync/sync_integrity_test.dart pins it).
select is(public.sync_digest() -> 'entities',
  '{"transaction": {"count": 2, "hash": "18b8b4082bea94434402a6e2537f44f8"},
    "account": {"count": 1, "hash": "3efc6d7165d3bb2a5abe190cd548b55c"}}'::jsonb,
  'live records only: their count and the md5 of id:version by id');
select is(public.sync_digest() -> 'balances',
  '[{"account_id": "acc", "currency_code": "PHP", "balance_minor": "-15700"}]'::jsonb,
  'the postings of live transactions summed per account and currency, as text');
select is(public.sync_digest() -> 'feed_version', '6'::jsonb,
  'the newest version held, a tombstone included');

------------------------------------------------------------------ exclude
select is(
  public.sync_digest(jsonb_build_array(
    jsonb_build_object('entity', 'transaction', 'id', upper(:t1)))) -> 'entities' -> 'transaction',
  '{"count": 1, "hash": "c4d55316dc45a26417006a3f85dd2608"}'::jsonb,
  'excluded records are left out (ids in any case)');
select is(
  public.sync_digest(jsonb_build_array(
    jsonb_build_object('entity', 'transaction', 'id', :t1))) -> 'balances' -> 0 -> 'balance_minor',
  '"-700"'::jsonb, 'and so are their postings');
select is(
  public.sync_digest(jsonb_build_array(
    jsonb_build_object('entity', 'account', 'id', :t1))) -> 'entities' -> 'transaction' -> 'count',
  '2'::jsonb, 'only the kind named');
select throws_ok($$ select public.sync_digest('{}') $$, '22023', null,
  'exclude must be a list');
select throws_ok($$ select public.sync_digest('[{"entity": "transaction"}]') $$,
  '22023', null, 'each excluded record names its kind and id');
select throws_ok(
  $$ select public.sync_digest((select jsonb_agg(jsonb_build_object(
       'entity', 'transaction', 'id', gen_random_uuid()::text))
     from generate_series(1, 1001))) $$,
  '54000', null, 'at most 1000 records are excluded');

------------------------------------------------------------------ isolation, privileges
select pg_temp.act_as('ben');
select is(public.sync_digest() -> 'entities', '{}'::jsonb,
  'another user''s digest holds none of it');
select pg_temp.act_as('ana');
set local role anon;
select throws_ok($$ select public.sync_digest() $$, '42501', null,
  'anonymous callers cannot ask for a digest');
set local role postgres;
set local role authenticated;
select lives_ok($$ select public.sync_digest() $$, 'a signed-in user can');
set local role postgres;

------------------------------------------------------------------ pruned
update centsy_sync.records set server_updated_at = now() - interval '181 days'
where id = :t3::uuid;
select is(centsy_sync.prune(), 1, 'the tombstone is dropped');
select is(public.sync_digest() -> 'pruned_through', '6'::jsonb,
  'the digest says the newest tombstone dropped');
select is(public.sync_digest() -> 'feed_version', '4'::jsonb,
  'and the newest version still held, which a full pull reaches');
select is(public.sync_digest() -> 'entities' -> 'transaction' -> 'count', '2'::jsonb,
  'live records are unchanged');

select * from finish();
rollback;
