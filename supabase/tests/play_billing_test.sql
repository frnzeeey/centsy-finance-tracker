-- Play Billing (M6.3, ADR-057): recording Play purchases for one account
-- only, finding them again for notifications, refunds, and that only the
-- service role (the billing Edge Functions) can do any of it. The
-- functions themselves are tested against a fake Google Play in
-- test/cloud/play_billing_live_test.dart.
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
  ('00000000-0000-4000-8000-0000000000f1', 'buyer@example.com', 'authenticated', 'authenticated'),
  ('00000000-0000-4000-8000-0000000000f2', 'other@example.com', 'authenticated', 'authenticated');

\set buyer '''00000000-0000-4000-8000-0000000000f1'''
\set other '''00000000-0000-4000-8000-0000000000f2'''
\set ref '''aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'''
\set life_ref '''bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'''

create function pg_temp.act_as(who text) returns void language sql as $$
  select set_config('request.jwt.claims', case who
    when 'buyer' then '{"sub":"00000000-0000-4000-8000-0000000000f1","role":"authenticated"}'
    else '' end, true)
$$;

------------------------------------------------------------------ privileges
select ok(
  not has_function_privilege(r, f, 'execute'),
  format('%s cannot run %s', r, f))
from unnest(array['anon', 'authenticated']) r,
     unnest(array[
       'public.billing_record_play(uuid, text, text, text, timestamptz, timestamptz, timestamptz, text)',
       'public.billing_play_owner(text)',
       'public.billing_revoke_play(text)']) f;
select ok(
  has_function_privilege('service_role', f, 'execute'),
  format('the service role can run %s', f))
from unnest(array[
  'public.billing_record_play(uuid, text, text, text, timestamptz, timestamptz, timestamptz, text)',
  'public.billing_play_owner(text)',
  'public.billing_revoke_play(text)']) f;

------------------------------------------------------------------ the table
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id, expires_at)
            values (%L, 'pro', 'play', 'centsy_pro_monthly', now()) $$, :buyer),
  '23514', null, 'a store purchase needs its reference');
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id, expires_at, store_ref)
            values (%L, 'pro', 'play', 'centsy_pro_monthly', now(), 'not-a-hash') $$, :buyer),
  '23514', null, 'the reference is a SHA-256 in hex');
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id, store_ref)
            values (%L, 'lifetime', 'server', 'x', %L) $$, :buyer, :ref),
  '23514', null, 'an operator grant has no store reference');
-- Operator grants stay one per account and product.
insert into centsy_billing.entitlements (user_id, tier, source, product_id)
  values (:buyer, 'lifetime', 'server', 'gift');
select throws_ok(
  format($$ insert into centsy_billing.entitlements (user_id, tier, source, product_id)
            values (%L, 'lifetime', 'server', 'gift') $$, :buyer),
  '23505', null, 'the same operator grant twice is refused');
delete from centsy_billing.entitlements where user_id = :buyer;

------------------------------------------------------------------ recording
set local role service_role;
select public.billing_record_play(:buyer, :ref, 'centsy_pro_monthly', 'pro',
    now() + interval '30 days', null, null, 'active') as first_id \gset
select isnt(:'first_id'::uuid, null, 'a subscription is recorded');
select is(
  (select owner from public.billing_play_owner(:ref)), :buyer::uuid,
  'and found again by its reference');
select is(
  (select product from public.billing_play_owner(:ref)), 'centsy_pro_monthly',
  'with its product');
select is(
  (select revoked from public.billing_play_owner(:ref)), false,
  'not revoked');
select is(
  (select count(*)::int from public.billing_play_owner(repeat('c', 64))), 0,
  'an unknown reference finds nothing');

-- Recording again updates the same row (renewal, then a yearly line item).
select is(
  public.billing_record_play(:buyer, :ref, 'centsy_pro_yearly', 'pro',
    now() + interval '365 days', null, null, 'active'),
  :'first_id'::uuid,
  'the same purchase again updates its row');
select throws_ok(
  format($$ select public.billing_record_play(%L, %L, 'centsy_pro_monthly', 'pro',
    now() + interval '30 days', null, null, 'active') $$, :other, :ref),
  'P0001', 'purchase_owned_elsewhere',
  'another account cannot record the same purchase');
set local role postgres;
select is(
  (select count(*)::int from centsy_billing.entitlements where store_ref = :ref), 1,
  'one row per purchase');
set local role service_role;

-- Grace keeps it; the claims follow.
select public.billing_record_play(:buyer, :ref, 'centsy_pro_monthly', 'pro',
  now() - interval '1 hour', now() + interval '6 days', null, 'in_grace_period');
set local role postgres;
select is(
  (select pro_until from centsy_billing.state(:buyer, now())) > now(), true,
  'in billing grace: still Pro');
set local role service_role;
select public.billing_record_play(:buyer, :ref, 'centsy_pro_monthly', 'pro',
  now() - interval '1 hour', null, null, 'on_hold');
set local role postgres;
select is(
  (select pro_until from centsy_billing.state(:buyer, now())), null,
  'on hold: not Pro');

------------------------------------------------------------------ refunds
set local role service_role;
select public.billing_record_play(:buyer, :life_ref, 'centsy_lifetime', 'lifetime',
  null, null, null, 'purchased');
set local role postgres;
select is(
  (select lifetime from centsy_billing.state(:buyer, now())), true,
  'lifetime recorded');
set local role service_role;
select is(public.billing_revoke_play(:life_ref), true, 'a refund is recorded');
select is(public.billing_revoke_play(repeat('d', 64)), false,
  'a refund of an unknown purchase changes nothing');
-- Read from Play again after the refund: revoked stays.
select public.billing_record_play(:buyer, :life_ref, 'centsy_lifetime', 'lifetime',
  null, null, null, 'purchased');
select is(
  (select revoked from public.billing_play_owner(:life_ref)), true,
  'a refund is final for that purchase');
set local role postgres;
select is(
  (select lifetime from centsy_billing.state(:buyer, now())), false,
  'lifetime ends with the refund');

------------------------------------------------------------------ the user
select pg_temp.act_as('buyer');
set local role authenticated;
select throws_ok(
  format($$ select public.billing_record_play(%L, %L, 'centsy_lifetime', 'lifetime',
    null, null, null, 'purchased') $$, :buyer, repeat('e', 64)),
  '42501', null, 'a signed-in user cannot record a purchase');
select throws_ok(
  format($$ select * from public.billing_play_owner(%L) $$, :ref),
  '42501', null, 'nor look one up');
set local role postgres;

-- Deleting the account deletes its purchases' rows.
delete from auth.users where id = :buyer;
select is(
  (select count(*)::int from centsy_billing.entitlements where store_ref in (:ref, :life_ref)), 0,
  'deleting the account deletes its rows');

select * from finish();
rollback;
