// Centsy Play purchase verification (M6.3, ADR-057).
//
// POST /functions/v1/billing-play {"productId", "purchaseToken"} with the
// signed-in user's access token. The function asks the Auth API who that
// is, reads the purchase from the Google Play Developer API, checks it was
// made for this account (the app sets Play's obfuscated account id to the
// SHA-256 of the user id), records it for the account and acknowledges it
// with Play. The app then asks the `entitlement` function for a new plan
// token. Nothing the app sends is trusted beyond identifying the purchase:
// the product, its state and its period come from Play.
//
// Answers:
//   200 {"status": "recorded", "tier", "active"}  recorded (active: gives
//       the tier now)
//   202 {"status": "pending"}    not paid yet; the app tries again later
//   200 {"status": "canceled"}   a pending purchase that never completed
//   400 {"error": "unknown_product" | "invalid_purchase" | "bad_request"}
//   401 {"error": "signed_out"}
//   409 {"error": "other_account"}  made for, or recorded by, another
//       Centsy account
//   502 {"error": "server"}, 503 {"error": "not_configured"}

import {
  acknowledge,
  answer,
  catalog,
  configured,
  PlayError,
  readPurchase,
  record,
  sha256hex,
  supabaseUrl,
} from "../_shared/play.ts";

const anonKey = Deno.env.get("SUPABASE_ANON_KEY");

// The signed-in user's id, or null.
async function whoIs(authorization: string, apikey: string): Promise<string | null> {
  const response = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: { apikey, Authorization: authorization },
  });
  if (!response.ok) return null;
  const user = await response.json().catch(() => null);
  return typeof user?.id === "string" ? user.id : null;
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return answer(405, { error: "method" });
  if (!configured) return answer(503, { error: "not_configured" });
  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return answer(401, { error: "signed_out" });
  }
  const body = await request.json().catch(() => null);
  const productId = body?.productId;
  const purchaseToken = body?.purchaseToken;
  if (
    typeof productId !== "string" || typeof purchaseToken !== "string" ||
    purchaseToken.length < 1 || purchaseToken.length > 4096
  ) {
    return answer(400, { error: "bad_request" });
  }
  if (!catalog[productId]) return answer(400, { error: "unknown_product" });

  try {
    const user = await whoIs(
      authorization,
      request.headers.get("apikey") ?? anonKey ?? "",
    );
    if (!user) return answer(401, { error: "signed_out" });

    const purchase = await readPurchase(productId, purchaseToken);
    if (purchase.accountRef !== null && purchase.accountRef !== await sha256hex(user)) {
      return answer(409, { error: "other_account" });
    }
    if (purchase.status === "pending") return answer(202, { status: "pending" });
    if (purchase.status === "canceled") return answer(200, { status: "canceled" });

    await record(user, await sha256hex(purchaseToken), purchase);
    if (!purchase.acknowledged && purchase.revoked === null) {
      // The app acknowledges too, so a failure here loses nothing.
      await acknowledge(purchase, purchaseToken).catch((e) =>
        console.error("acknowledge failed", `${e}`)
      );
    }
    const active = purchase.revoked === null &&
      (purchase.expires === null ||
        Date.parse(purchase.grace ?? purchase.expires) > Date.now());
    return answer(200, { status: "recorded", tier: purchase.tier, active });
  } catch (e) {
    if (e instanceof PlayError && e.status !== 502) {
      return answer(e.status, { error: e.code ?? "server" });
    }
    console.error("billing-play failed", `${e}`);
    return answer(502, { error: "server" });
  }
});
