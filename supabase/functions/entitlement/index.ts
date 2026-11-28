// Centsy entitlement tokens (M6.2, ADR-056).
//
// POST /functions/v1/entitlement with the signed-in user's access token
// answers {"token": "<payload>.<signature>"}: the claims of
// public.entitlement_claims() for that user, with the key id, signed with
// Ed25519. The app verifies the signature with the public key it was
// built with and trusts the token only for the user named in `sub`
// (FREEMIUM_STRATEGY section 6). A client flag is never trusted.
//
// The function holds only the signing key. It reads the claims through
// the API with the caller's own token, so the database checks who is
// asking (and an invalid token gets nothing); it never uses the service
// role key.
//
// Secrets (supabase/functions/.env locally, `supabase secrets set` on the
// hosted project, never in git):
//   CENTSY_ENTITLEMENT_SIGNING_JWK  the private key, an Ed25519 JWK
//   CENTSY_ENTITLEMENT_KEY_ID       its id, matched by the app's key list
//
// Token: base64url(JSON payload) "." base64url(signature over the first
// part's ASCII bytes). Payload: v, sub, iat, refresh_after, tiers (from
// the database), kid and typ "centsy.entitlement".

const signingJwk = Deno.env.get("CENTSY_ENTITLEMENT_SIGNING_JWK");
const keyId = Deno.env.get("CENTSY_ENTITLEMENT_KEY_ID");
const supabaseUrl = Deno.env.get("SUPABASE_URL");
const anonKey = Deno.env.get("SUPABASE_ANON_KEY");

let signingKey: Promise<CryptoKey> | undefined;

function key(): Promise<CryptoKey> {
  signingKey ??= crypto.subtle.importKey(
    "jwk",
    JSON.parse(signingJwk!),
    { name: "Ed25519" },
    false,
    ["sign"],
  );
  return signingKey;
}

function base64url(bytes: Uint8Array): string {
  let text = "";
  for (const b of bytes) text += String.fromCharCode(b);
  return btoa(text).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function answer(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return answer(405, { error: "method" });
  if (!signingJwk || !keyId || !supabaseUrl) {
    return answer(503, { error: "not_configured" });
  }
  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return answer(401, { error: "signed_out" });
  }
  const apikey = request.headers.get("apikey") ?? anonKey ?? "";

  let claims: Record<string, unknown>;
  try {
    const response = await fetch(`${supabaseUrl}/rest/v1/rpc/entitlement_claims`, {
      method: "POST",
      headers: {
        apikey,
        Authorization: authorization,
        "Content-Type": "application/json",
      },
      body: "{}",
    });
    if (response.status === 401 || response.status === 403) {
      return answer(401, { error: "signed_out" });
    }
    if (!response.ok) {
      // The database refused (28000 without a user): no details out.
      const error = await response.json().catch(() => ({}));
      if (error?.code === "28000") return answer(401, { error: "signed_out" });
      console.error("entitlement_claims failed", response.status, error?.code);
      return answer(502, { error: "server" });
    }
    claims = await response.json();
  } catch (e) {
    console.error("entitlement_claims unreachable", `${e}`);
    return answer(502, { error: "server" });
  }

  const payload = { ...claims, kid: keyId, typ: "centsy.entitlement" };
  const body = base64url(new TextEncoder().encode(JSON.stringify(payload)));
  try {
    const signature = await crypto.subtle.sign(
      { name: "Ed25519" },
      await key(),
      new TextEncoder().encode(body),
    );
    return answer(200, { token: `${body}.${base64url(new Uint8Array(signature))}` });
  } catch (e) {
    console.error("signing failed", `${e}`);
    return answer(503, { error: "not_configured" });
  }
});
