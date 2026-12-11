// Google Play purchases for Centsy's billing functions (M6.3, ADR-057).
//
// Reads purchases from the Google Play Developer API with a service
// account, turns what Play says into an entitlement row, and records it
// through the database functions only the service role may run.
//
// Secrets (supabase/functions/.env locally, `supabase secrets set` on the
// hosted project, never in git):
//   CENTSY_PLAY_PACKAGE          the Android app id (com.frnz.centsy)
//   CENTSY_PLAY_SERVICE_ACCOUNT  the service account's JSON key, with the
//                                "View financial data" and "Manage orders"
//                                permissions in Play Console
//   CENTSY_PLAY_RTDN_SECRET      the secret in the notification push URL
// Local tests only (production uses Google's addresses):
//   CENTSY_PLAY_API_URL, CENTSY_GOOGLE_TOKEN_URL

export const playPackage = Deno.env.get("CENTSY_PLAY_PACKAGE");
const serviceAccount = Deno.env.get("CENTSY_PLAY_SERVICE_ACCOUNT");
const apiUrl = Deno.env.get("CENTSY_PLAY_API_URL") ??
  "https://androidpublisher.googleapis.com";
const tokenUrl = Deno.env.get("CENTSY_GOOGLE_TOKEN_URL") ??
  "https://oauth2.googleapis.com/token";
export const supabaseUrl = Deno.env.get("SUPABASE_URL");
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

export const configured = Boolean(
  playPackage && serviceAccount && supabaseUrl && serviceKey,
);

// The products the app sells, and what each gives. Anything else is
// refused: the tier always comes from here, never from the app.
export const catalog: Record<string, { tier: "pro" | "lifetime"; kind: "subscription" | "product" }> = {
  centsy_pro_monthly: { tier: "pro", kind: "subscription" },
  centsy_pro_yearly: { tier: "pro", kind: "subscription" },
  centsy_lifetime: { tier: "lifetime", kind: "product" },
};

// How long a subscription in Play's billing grace period stays Pro from
// each time it is read, when no notification ends it sooner (ADR-057).
const graceStep = 7 * 24 * 3600 * 1000;

export class PlayError extends Error {
  constructor(readonly status: number, readonly code?: string) {
    super(`play ${status}${code ? ` ${code}` : ""}`);
  }
}

export function answer(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

function base64url(bytes: Uint8Array): string {
  let text = "";
  for (const b of bytes) text += String.fromCharCode(b);
  return btoa(text).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export async function sha256hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// --- Google sign-in with the service account (OAuth 2 JWT bearer). ---

let access: { token: string; until: number } | undefined;

async function accessToken(): Promise<string> {
  if (access && access.until > Date.now() + 60_000) return access.token;
  const account = JSON.parse(serviceAccount!);
  const pem = String(account.private_key)
    .replace(/-----[^-]+-----/g, "")
    .replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const now = Math.floor(Date.now() / 1000);
  const encode = (o: unknown) => base64url(new TextEncoder().encode(JSON.stringify(o)));
  const unsigned = `${encode({ alg: "RS256", typ: "JWT" })}.${
    encode({
      iss: account.client_email,
      scope: "https://www.googleapis.com/auth/androidpublisher",
      aud: tokenUrl,
      iat: now,
      exp: now + 3600,
    })
  }`;
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  const response = await fetch(tokenUrl, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${base64url(new Uint8Array(signature))}`,
    }),
  });
  if (!response.ok) throw new PlayError(502, "google_sign_in");
  const body = await response.json();
  access = {
    token: body.access_token,
    until: Date.now() + Number(body.expires_in ?? 3600) * 1000,
  };
  return access.token;
}

async function play(method: string, path: string): Promise<Record<string, any>> {
  const response = await fetch(
    `${apiUrl}/androidpublisher/v3/applications/${encodeURIComponent(playPackage!)}/purchases/${path}`,
    { method, headers: { Authorization: `Bearer ${await accessToken()}` } },
  );
  if (response.status === 400 || response.status === 404 || response.status === 410) {
    throw new PlayError(400, "invalid_purchase");
  }
  if (!response.ok) throw new PlayError(502, `play_${response.status}`);
  const text = await response.text();
  return text ? JSON.parse(text) : {};
}

// --- What Play says about a purchase, as an entitlement. ---

export type Purchase = {
  // pending: not paid yet (nothing recorded); canceled: a pending purchase
  // that never completed (nothing recorded); known: record it.
  status: "known" | "pending" | "canceled";
  product: string;
  tier: "pro" | "lifetime";
  kind: "subscription" | "product";
  expires: string | null;
  grace: string | null;
  revoked: string | null;
  state: string;
  accountRef: string | null;
  acknowledged: boolean;
  // The purchase this one replaces (a switch between monthly and yearly,
  // M6.5): Play's linkedPurchaseToken. Null for one-time products.
  linked: string | null;
};

const iso = (ms: number) => new Date(ms).toISOString();

// Reads [token] from Play. [product] is what the app (or the row) says it
// is; for a subscription Play's own line item decides. Throws PlayError.
export async function readPurchase(product: string, token: string): Promise<Purchase> {
  const entry = catalog[product];
  if (!entry) throw new PlayError(400, "unknown_product");
  const now = Date.now();
  const t = encodeURIComponent(token);
  if (entry.kind === "product") {
    const p = await play("GET", `products/${encodeURIComponent(product)}/tokens/${t}`);
    const purchaseState = Number(p.purchaseState ?? 0);
    return {
      status: purchaseState === 2 ? "pending" : "known",
      product,
      tier: entry.tier,
      kind: "product",
      expires: null,
      grace: null,
      // 1: canceled (refunded or revoked).
      revoked: purchaseState === 1 ? iso(now) : null,
      state: purchaseState === 1 ? "canceled" : purchaseState === 2 ? "pending" : "purchased",
      accountRef: p.obfuscatedExternalAccountId ?? null,
      acknowledged: Number(p.acknowledgementState ?? 0) === 1,
      linked: null,
    };
  }
  const s = await play("GET", `subscriptionsv2/tokens/${t}`);
  const items: Record<string, any>[] = s.lineItems ?? [];
  const item = items.find((i) => catalog[i.productId]?.kind === "subscription");
  if (!item) throw new PlayError(400, "unknown_product");
  const state = String(s.subscriptionState ?? "SUBSCRIPTION_STATE_UNSPECIFIED");
  const expiry = Date.parse(item.expiryTime ?? "") || now;
  let expires = Math.min(expiry, now);
  let grace: number | null = null;
  switch (state) {
    case "SUBSCRIPTION_STATE_ACTIVE":
    case "SUBSCRIPTION_STATE_CANCELED": // Pro until the paid period ends.
      expires = expiry;
      break;
    case "SUBSCRIPTION_STATE_IN_GRACE_PERIOD":
      expires = expiry;
      grace = Math.max(expiry, now) + graceStep;
      break;
    // ON_HOLD, PAUSED, EXPIRED and anything newer: not Pro now.
  }
  return {
    status: state === "SUBSCRIPTION_STATE_PENDING"
      ? "pending"
      : state === "SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED"
      ? "canceled"
      : "known",
    product: item.productId,
    tier: catalog[item.productId].tier,
    kind: "subscription",
    expires: iso(expires),
    grace: grace === null ? null : iso(grace),
    revoked: null,
    state: state.replace("SUBSCRIPTION_STATE_", "").toLowerCase(),
    accountRef: s.externalAccountIdentifiers?.obfuscatedExternalAccountId ?? null,
    acknowledged: s.acknowledgementState === "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED",
    linked: typeof s.linkedPurchaseToken === "string" && s.linkedPurchaseToken
      ? s.linkedPurchaseToken
      : null,
  };
}

// Tells Play the purchase was delivered, so it is not refunded after
// three days. The app acknowledges too; either is enough.
export async function acknowledge(purchase: Purchase, token: string): Promise<void> {
  const t = encodeURIComponent(token);
  const p = encodeURIComponent(purchase.product);
  await play(
    "POST",
    purchase.kind === "product"
      ? `products/${p}/tokens/${t}:acknowledge`
      : `subscriptions/${p}/tokens/${t}:acknowledge`,
  );
}

// --- The database, as the service role. ---

async function rpc(name: string, body: Record<string, unknown>): Promise<any> {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: {
      apikey: serviceKey!,
      Authorization: `Bearer ${serviceKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });
  const result = await response.json().catch(() => null);
  if (!response.ok) {
    if (result?.message === "purchase_owned_elsewhere") {
      throw new PlayError(409, "other_account");
    }
    console.error(`${name} failed`, response.status, result?.code);
    throw new PlayError(502, "database");
  }
  return result;
}

export function record(owner: string, ref: string, p: Purchase): Promise<string> {
  return rpc("billing_record_play", {
    owner,
    ref,
    product: p.product,
    tier: p.tier,
    expires: p.expires,
    grace: p.grace,
    revoked: p.revoked,
    state: p.state,
  });
}

export async function owner(
  ref: string,
): Promise<{ owner: string; product: string; revoked: boolean } | null> {
  const rows = await rpc("billing_play_owner", { ref });
  return Array.isArray(rows) && rows.length ? rows[0] : null;
}

export function revoke(ref: string): Promise<boolean> {
  return rpc("billing_revoke_play", { ref });
}
