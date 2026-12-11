-- Entitlements (M6.2, ADR-056): the claims public.entitlement_claims()
-- answers for the `entitlement` Edge Function to sign, the table's rules,
-- and the server-side gate on sync and backup uploads, off and on. The
-- signed token itself is tested through the function in
-- test/cloud/entitlement_live_test.dart.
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

-- Storage refuses deletes outside its API unless this is set.
set local storage.allow_delete_query = 'true';

insert into auth.users (id, email, aud, role) values
  ('00000000-0000-4000-8000-0000000000e1', 'free@example.com', 'authenticated', 'authenticated'),
  ('00000000-0000-4000-8000-0000000000e2', 'pro@example.com', 'authenticated', 'authenticated'),
  ('00000000-0000-4000-8000-0000000000e3', 'life@example.com', 'authenticated', 'authenticated'),
  ('00000000-0000-4000-8000-0000000000e4', 'both@example.com', 'authenticated', 'authenticated');

create function pg_temp.act_as(who text) returns void language sql as $$
  select set_config('request.jwt.claims', case who
    when 'free' then '{"sub":"00000000-0000-4000-8000-0000000000e1","role":"authenticated"}'
    when 'pro' then '{"sub":"00000000-0000-4000-8000-0000000000e2","role":"authenticated"}'
    when 'life' then '{"sub":"00000000-0000-4000-8000-0000000000e3","role":"authenticated"}'
    when 'both' then '{"sub":"00000000-0000-4000-8000-0000000000e4","role":"authenticated"}'
    else '' end, true)
$$;

-- One push of a new profile record by the signed-in user.
create function pg_temp.push(device text, change text, record text) returns jsonb
language sql as $$
  select public.sync_push(device::uuid, 12, jsonb_build_array(jsonb_build_object(
    'change_id', change, 'entity', 'profile', 'id', record, 'op', 'upsert',
    'base_server_version', null, 'hlc', '1764201600000:0:d1',
    'payload', jsonb_build_object('id', record))))
$$;
grant execute on function pg_temp.push(text, text, text) to authenticated;

\set free '''00000000-0000-4000-8000-0000000000e1'''
\set pro '''00000000-0000-4000-8000-0000000000e2'''
\set life '''00000000-0000-4000-8000-0000000000e3'''
\set both '''00000000-0000-4000-8000-0000000000e4'''

------------------------------------------------------------------ privileges
select ok(
  not has_function_privilege('anon', 'public.entitlement_claims()', 'execute'),
  'anon cannot ask for claims');
select ok(
  has_function_privilege('authenticated', 'public.entitlement_claims()', 'execute'),
  'a signed-in user can');
select ok(
  not has_table_privilege('authenticated', 'centsy_billing.entitlements', 'select'),
  'a signed-in user cannot read the table');
select ok(
  not has_table_privilege('authenticated', 'centsy_billing.entitlements', 'insert'),
  'nor write it');
select ok(
  not has_table_privilege('authenticated', 'centsy_billing.settings', 'update'),
  'nor turn the gate off');
select ok(
  not has_function_privilege('authenticated',
    'centsy_billing.state(uuid, timestamp with time zone)', 'execute'),
  'nor read anyone''s state');
select ok(
  has_function_privilege('authenticated', 'centsy_billing.cloud_allowed()', 'execute'),
  'the storage policy helper is callable (it answers for the caller only)');
select ok(
  not has_function_privilege('anon', 'centsy_billing.cloud_allowed()', 'execute'),
  'but not by anon');
select ok(
  not has_function_privilege('authenticated',
    'centsy_sync.sync_push(uuid, integer, jsonb)', 'execute'),
  'the unchecked push is not callable');
select ok(
  not has_function_privilege('authenticated', 'centsy_sync.sync_pull(bigint, integer)', 'execute'),
  'nor the unchecked pull');
select ok(
  not has_function_privilege('authenticated', 'centsy_sync.sync_digest(jsonb)', 'execute'),
  'nor the unchecked digest');
select ok(
  has_function_privilege('authenticated', 'public.sync_push(uuid, integer, jsonb)', 'execute')
  and has_function_privilege('authenticated', 'public.sync_pull(bigint, integer)', 'execute')
  and has_function_privilege('authenticated', 'public.sync_digest(jsonb)', 'execute'),
  'the checked sync functions are');
select ok(
  not has_function_privilege('anon', 'public.sync_push(uuid, integer, jsonb)', 'execute'),
  'anon still cannot sync');
select is(
  (select enforce_cloud from centsy_billing.settings), false,
  'the gate is off until Pro can be bought (M6.3)');

------------------------------------------------------------------ rules
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id, expires_at)
    values (%L, 'lifetime', 'server', 'x', now()) $$, :free),
  '23514', null, 'lifetime has no end');
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id)
    values (%L, 'pro', 'server', 'x') $$, :free),
  '23514', null, 'a subscription has one');
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id, expires_at, grace_until)
    values (%L, 'pro', 'server', 'x', now(), now() - interval '1 day') $$, :free),
  '23514', null, 'grace never ends before the period');
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id)
    values (%L, 'family', 'server', 'x') $$, :free),
  '23514', null, 'only known tiers');
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id)
    values (%L, 'lifetime', 'web', 'x') $$, :free),
  '23514', null, 'only known sources');

insert into centsy_billing.entitlements (user_id, tier, source, product_id, expires_at) values
  (:pro, 'pro', 'server', 'pro_yearly', now() + interval '30 days'),
  (:both, 'pro', 'server', 'pro_monthly', now() + interval '2 days');
insert into centsy_billing.entitlements (user_id, tier, source, product_id) values
  (:life, 'lifetime', 'server', 'pro_lifetime'),
  (:both, 'lifetime', 'server', 'pro_lifetime');

select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id)
    values (%L, 'lifetime', 'server', 'pro_lifetime') $$, :life),
  '23505', null, 'one row per purchase');

------------------------------------------------------------------ claims
set local role anon;
select pg_temp.act_as('nobody');
select throws_ok('select public.entitlement_claims()', '42501', null,
  'signed out, claims cannot be asked for');
set local role postgres;

set local role authenticated;
select pg_temp.act_as('nobody');
select throws_ok('select public.entitlement_claims()', '28000', null,
  'without a user, it refuses');

select pg_temp.act_as('free');
select is(public.entitlement_claims() -> 'tiers', '[]'::jsonb, 'Free has no tiers');
select is(public.entitlement_claims() ->> 'sub', :free, 'bound to the caller');
select is((public.entitlement_claims() ->> 'v')::int, 1, 'version 1');
select is((public.entitlement_claims() ->> 'iat')::bigint,
  floor(extract(epoch from now()))::bigint, 'made now');
select is(
  (public.entitlement_claims() ->> 'refresh_after')::bigint
    - (public.entitlement_claims() ->> 'iat')::bigint,
  86400::bigint, 'asked again after a day');

select pg_temp.act_as('pro');
select is(jsonb_array_length(public.entitlement_claims() -> 'tiers'), 1, 'Pro has one tier');
select is(public.entitlement_claims() #>> '{tiers,0,tier}', 'pro', 'it is pro');
select is(
  (public.entitlement_claims() #>> '{tiers,0,until}')::bigint,
  floor(extract(epoch from now() + interval '21 days'))::bigint,
  'a month left: trusted offline for a week plus 14 days');
select is(public.entitlement_claims() ->> 'sub', :pro, 'bound to that caller');

select pg_temp.act_as('life');
select is(public.entitlement_claims() -> 'tiers',
  '[{"tier": "lifetime", "until": null}]'::jsonb, 'lifetime never ends');

select pg_temp.act_as('both');
select is(public.entitlement_claims() -> 'tiers',
  jsonb_build_array(
    jsonb_build_object('tier', 'pro',
      'until', floor(extract(epoch from now() + interval '16 days'))::bigint),
    jsonb_build_object('tier', 'lifetime', 'until', null)),
  'two days left: the period end plus 14 days, and lifetime after it');
set local role postgres;

-- The store retrying a payment extends the period.
update centsy_billing.entitlements set expires_at = now() - interval '1 day',
  grace_until = now() + interval '3 days' where user_id = :both and tier = 'pro';
set local role authenticated;
select pg_temp.act_as('both');
select is((public.entitlement_claims() #>> '{tiers,0,until}')::bigint,
  floor(extract(epoch from now() + interval '17 days'))::bigint,
  'billing grace counts as the period');
set local role postgres;

-- Ended, or refunded: gone.
update centsy_billing.entitlements set grace_until = null where user_id = :both and tier = 'pro';
update centsy_billing.entitlements set revoked_at = now() where user_id = :life;
set local role authenticated;
select pg_temp.act_as('both');
select is(public.entitlement_claims() -> 'tiers',
  '[{"tier": "lifetime", "until": null}]'::jsonb, 'an ended subscription is gone');
select pg_temp.act_as('life');
select is(public.entitlement_claims() -> 'tiers', '[]'::jsonb, 'a refunded lifetime is gone');
set local role postgres;

------------------------------------------------------------------ gate off
set local role authenticated;
select pg_temp.act_as('free');
select lives_ok(
  $$ select pg_temp.push('00000000-0000-4000-8000-0000000000d1',
       '00000000-0000-4000-8000-0000000000c1', '00000000-0000-4000-8000-0000000000f1') $$,
  'gate off: Free syncs');
select lives_ok('select public.sync_pull(0, 10)', 'and pulls');
select lives_ok('select public.sync_digest()', 'and checks');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261201-090000.centsy') $$, :free),
  'and backs up');
set local role postgres;

------------------------------------------------------------------ gate on
update centsy_billing.settings set enforce_cloud = true;
set local role authenticated;

select pg_temp.act_as('free');
select ok(not centsy_billing.cloud_allowed(), 'gate on: Free has no cloud');
select throws_ok(
  $$ select pg_temp.push('00000000-0000-4000-8000-0000000000d1',
       '00000000-0000-4000-8000-0000000000c2', '00000000-0000-4000-8000-0000000000f2') $$,
  'P0001', 'not_entitled', 'Free cannot push');
select throws_ok('select public.sync_pull(0, 10)', 'P0001', 'not_entitled', 'nor pull');
select throws_ok('select public.sync_digest()', 'P0001', 'not_entitled', 'nor check');
select throws_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261201-100000.centsy') $$, :free),
  '42501', null, 'nor back up');
select is(
  (select count(*)::int from storage.objects where bucket_id = 'backups'
     and (storage.foldername(name))[1] = :free),
  1, 'its existing backup is still listed');
select lives_ok(
  format($$ delete from storage.objects where bucket_id = 'backups'
     and name = '%s/centsy-backup-20261201-090000.centsy' $$, :free),
  'and can be deleted');
set local role postgres;
select is(
  (select count(*)::int from centsy_sync.records where user_id = :free), 1,
  'nothing more was stored for Free');
set local role authenticated;

select pg_temp.act_as('life');
select throws_ok(
  $$ select pg_temp.push('00000000-0000-4000-8000-0000000000d3',
       '00000000-0000-4000-8000-0000000000c3', '00000000-0000-4000-8000-0000000000f3') $$,
  'P0001', 'not_entitled', 'refunded lifetime cannot sync');
select pg_temp.act_as('both');
select throws_ok(
  $$ select pg_temp.push('00000000-0000-4000-8000-0000000000d4',
       '00000000-0000-4000-8000-0000000000c4', '00000000-0000-4000-8000-0000000000f4') $$,
  'P0001', 'not_entitled', 'lifetime alone is local only (D-3)');

select pg_temp.act_as('pro');
select ok(centsy_billing.cloud_allowed(), 'Pro has the cloud');
select lives_ok(
  $$ select pg_temp.push('00000000-0000-4000-8000-0000000000d5',
       '00000000-0000-4000-8000-0000000000c5', '00000000-0000-4000-8000-0000000000f5') $$,
  'Pro syncs');
select lives_ok('select public.sync_pull(0, 10)', 'and pulls');
select lives_ok('select public.sync_digest()', 'and checks');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name) values
    ('backups', '%s/centsy-backup-20261201-110000.centsy') $$, :pro),
  'and backs up');

-- Signed out is still refused as before, not as a plan problem.
select pg_temp.act_as('nobody');
select throws_ok('select public.sync_pull(0, 10)', '28000', null,
  'without a user, sync says sign in');
set local role postgres;

-- Another account's Pro doesn't count, and an expired one stops at once.
update centsy_billing.entitlements set expires_at = now() - interval '1 second'
  where user_id = :pro;
set local role authenticated;
select pg_temp.act_as('pro');
select throws_ok('select public.sync_pull(0, 10)', 'P0001', 'not_entitled',
  'an expired subscription is refused');
set local role postgres;

select * from finish();
rollback;
