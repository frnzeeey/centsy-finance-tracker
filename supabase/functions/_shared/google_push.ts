// Pub/Sub signed push (M7.6, ADR-067; finding F3 of the M7.2 review).
//
// A push subscription with authentication on sends each message with
//   Authorization: Bearer <Google-signed OIDC ID token>
// The token is checked here before anything else: an RS256 signature by
// one of Google's published keys, issued by Google, for this function
// (the audience set on the subscription), on behalf of the service account
// the subscription pushes as, with a verified email, and not expired.
// Nothing secret travels in the URL, so access logs hold nothing to reuse.

const certsUrl = Deno.env.get("CENTSY_GOOGLE_CERTS_URL") ??
  "https://www.googleapis.com/oauth2/v3/certs";

/// The service account the push subscription authenticates as.
export const pushAccount = Deno.env.get("CENTSY_PLAY_PUSH_ACCOUNT");

/// The audience set on the push subscription.
export const pushAudience = Deno.env.get("CENTSY_PLAY_PUSH_AUDIENCE");

const issuers = new Set(["https://accounts.google.com", "accounts.google.com"]);

// Clock difference allowed between Google and this server.
const skewSeconds = 60;

type Jwk = JsonWebKey & { kid?: string };

let keys: Map<string, CryptoKey> | null = null;
let fetchedAt = 0;

async function loadKeys(): Promise<Map<string, CryptoKey>> {
  const response = await fetch(certsUrl);
  if (!response.ok) throw new Error(`certs ${response.status}`);
  const body = await response.json() as { keys?: Jwk[] };
  const found = new Map<string, CryptoKey>();
  for (const jwk of body.keys ?? []) {
    if (jwk.kty !== "RSA" || !jwk.kid) continue;
    found.set(
      jwk.kid,
      await crypto.subtle.importKey(
        "jwk",
        { kty: "RSA", n: jwk.n, e: jwk.e, alg: "RS256", ext: true },
        { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
        false,
        ["verify"],
      ),
    );
  }
  keys = found;
  fetchedAt = Date.now();
  return found;
}

// Google rotates its keys every few days and publishes the next one ahead,
// so an unknown key id means the list is old: fetch it again, at most once
// every 10 seconds (made-up ids cannot make it fetch more often).
async function keyFor(kid: string): Promise<CryptoKey | undefined> {
  let current = keys;
  if (current === null || Date.now() - fetchedAt > 3600_000) {
    current = await loadKeys();
  }
  if (!current.has(kid) && Date.now() - fetchedAt > 10_000) {
    current = await loadKeys();
  }
  return current.get(kid);
}

function decode(part: string): Uint8Array {
  const b64 = part.replace(/-/g, "+").replace(/_/g, "/");
  const padded = b64 + "=".repeat((4 - b64.length % 4) % 4);
  return Uint8Array.from(atob(padded), (c) => c.charCodeAt(0));
}

function json(part: string): Record<string, unknown> | null {
  try {
    const value = JSON.parse(new TextDecoder().decode(decode(part)));
    return value && typeof value === "object" ? value : null;
  } catch {
    return null;
  }
}

/// Whether [request] carries a valid push token. Throws only when Google's
/// keys can't be fetched (the caller answers 5xx, so Pub/Sub sends again).
export async function signedPush(request: Request): Promise<boolean> {
  if (!pushAccount || !pushAudience) return false;
  const header = request.headers.get("authorization") ?? "";
  const match = /^Bearer ([\w-]+)\.([\w-]+)\.([\w-]+)$/.exec(header);
  if (!match) return false;
  const [, head64, claims64, signature64] = match;

  const head = json(head64);
  const claims = json(claims64);
  if (head?.alg !== "RS256" || typeof head.kid !== "string" || !claims) {
    return false;
  }

  const key = await keyFor(head.kid);
  if (!key) return false;
  const valid = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    key,
    decode(signature64),
    new TextEncoder().encode(`${head64}.${claims64}`),
  );
  if (!valid) return false;

  const now = Math.floor(Date.now() / 1000);
  return issuers.has(String(claims.iss)) &&
    claims.aud === pushAudience &&
    claims.email === pushAccount &&
    claims.email_verified === true &&
    typeof claims.exp === "number" && claims.exp > now - skewSeconds &&
    typeof claims.iat === "number" && claims.iat < now + skewSeconds;
}
