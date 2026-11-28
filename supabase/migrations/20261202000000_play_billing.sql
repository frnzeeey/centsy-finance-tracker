-- Centsy Play Billing (M6.3, ADR-057).
--
-- Purchases made in the Android app are verified by the `billing-play`
-- Edge Function with the Google Play Developer API and recorded here, one
-- entitlement row per store purchase. Play's real-time developer
-- notifications (RTDN) reach the `billing-play-rtdn` function, which reads
-- the purchase from Play again and records what it says now: renewals,
-- cancellations, billing grace, holds, expiry, refunds and revocations.
--
-- Only the server writes these rows, through the two functions below,
-- which only the service role may run (the Edge Functions hold that key;
-- the app never does). A purchase belongs to the first account that
-- records it: the same Play purchase cannot give a second account Pro.
--
-- Purchase tokens are never stored: rows keep the token's SHA-256 (hex),
-- enough to find the row again when the app restores it or Play sends a
-- notification carrying the token.

-- Each store purchase is its own row, found by its reference. Rows an
-- operator adds (`source = 'server'`, M6.2) have no reference and stay
-- one per account and product.
alter table centsy_billing.entitlements
  add column store_ref text check (store_ref ~ '^[0-9a-f]{64}$'),
  add column store_state text check (length(store_state) <= 64),
  add column verified_at timestamptz,
  drop constraint entitlements_user_id_source_product_id_key,
  add constraint entitlements_store_ref check ((source = 'server') = (store_ref is null));
create unique index entitlements_store_purchase
  on centsy_billing.entitlements (source, store_ref) where store_ref is not null;
create unique index entitlements_server_grant
  on centsy_billing.entitlements (user_id, product_id) where source = 'server';

-- Records what Play says about a purchase now (ADR-057). Raises
-- `purchase_owned_elsewhere` (P0001) when another account recorded it
-- first; nothing changes then. Answers the row's id.
create function public.billing_record_play(
  owner uuid,
  ref text,
  product text,
  tier text,
  expires timestamptz,
  grace timestamptz,
  revoked timestamptz,
  state text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  existing record;
  row_id uuid;
begin
  select e.id, e.user_id into existing
    from centsy_billing.entitlements e
   where e.source = 'play' and e.store_ref = ref
   for update;
  if found and existing.user_id <> owner then
    raise exception 'purchase_owned_elsewhere' using errcode = 'P0001',
      hint = 'This purchase belongs to another Centsy account.';
  end if;
  if found then
    update centsy_billing.entitlements e set
      product_id = product,
      tier = billing_record_play.tier,
      expires_at = expires,
      grace_until = grace,
      -- A refund or revocation is final for that purchase.
      revoked_at = coalesce(e.revoked_at, revoked),
      store_state = state,
      verified_at = now(),
      updated_at = now()
     where e.id = existing.id;
    return existing.id;
  end if;
  insert into centsy_billing.entitlements
    (user_id, tier, source, product_id, expires_at, grace_until, revoked_at,
     store_ref, store_state, verified_at)
  values
    (owner, billing_record_play.tier, 'play', product, expires, grace, revoked,
     ref, state, now())
  returning id into row_id;
  return row_id;
end $$;

-- The account that recorded a Play purchase, for notifications: null
-- when no account has (the app has not reported it yet).
create function public.billing_play_owner(ref text)
returns table (owner uuid, product text, revoked boolean)
language sql stable security definer set search_path = '' as $$
  select e.user_id, e.product_id, e.revoked_at is not null
    from centsy_billing.entitlements e
   where e.source = 'play' and e.store_ref = ref
$$;

revoke all on function public.billing_record_play(uuid, text, text, text, timestamptz, timestamptz, timestamptz, text)
  from public, anon, authenticated;
revoke all on function public.billing_play_owner(text) from public, anon, authenticated;
grant execute on function public.billing_record_play(uuid, text, text, text, timestamptz, timestamptz, timestamptz, text)
  to service_role;
grant execute on function public.billing_play_owner(text) to service_role;

-- Marks a Play purchase refunded or revoked (a voided-purchase or
-- revocation notification). Answers whether an account had recorded it.
create function public.billing_revoke_play(ref text) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  update centsy_billing.entitlements e
     set revoked_at = coalesce(e.revoked_at, now()),
         store_state = 'revoked',
         updated_at = now()
   where e.source = 'play' and e.store_ref = ref;
  return found;
end $$;
revoke all on function public.billing_revoke_play(text) from public, anon, authenticated;
grant execute on function public.billing_revoke_play(text) to service_role;
