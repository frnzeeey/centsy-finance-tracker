// Centsy Play real-time developer notifications (M6.3, ADR-057).
//
// Google Play publishes a notification to a Pub/Sub topic whenever a
// purchase changes; a push subscription posts it here:
//   POST /functions/v1/billing-play-rtdn?secret=<CENTSY_PLAY_RTDN_SECRET>
//
// A notification is only a hint. For a subscription or a one-time product
// the function reads the purchase from Play again and records what Play
// says now (renewed, canceled, in grace, on hold, expired, revoked), so a
// forged notification can at most cause a re-read. A voided purchase
// (refund or chargeback) is revoked. Purchases no account has recorded yet
// are left alone: the app reports them when it sees them.
//
// Answers 200 when handled or ignored (Pub/Sub stops sending it) and 5xx
// when it should be sent again (Play or the database failed).

import {
  answer,
  configured,
  owner,
  PlayError,
  playPackage,
  readPurchase,
  record,
  revoke,
  sha256hex,
} from "../_shared/play.ts";

const secret = Deno.env.get("CENTSY_PLAY_RTDN_SECRET");

// Play's subscription notification types that end a purchase for good.
const SUBSCRIPTION_REVOKED = 12;

function sameSecret(given: string, expected: string): boolean {
  const a = new TextEncoder().encode(given);
  const b = new TextEncoder().encode(expected);
  let diff = a.length ^ b.length;
  for (let i = 0; i < b.length; i++) diff |= (a[i] ?? 0) ^ b[i];
  return diff === 0;
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return answer(405, { error: "method" });
  if (!configured || !secret) return answer(503, { error: "not_configured" });
  const given = new URL(request.url).searchParams.get("secret") ?? "";
  if (!sameSecret(given, secret)) return answer(401, { error: "forbidden" });

  let note: Record<string, any>;
  try {
    const push = await request.json();
    note = JSON.parse(atob(push.message.data));
  } catch {
    return answer(200, { ignored: "unreadable" }); // Sending again won't help.
  }
  if (note.packageName !== playPackage) return answer(200, { ignored: "package" });

  const sub = note.subscriptionNotification;
  const one = note.oneTimeProductNotification;
  const voided = note.voidedPurchaseNotification;
  const token: unknown = (sub ?? one ?? voided)?.purchaseToken;
  if (typeof token !== "string" || !token) return answer(200, { ignored: "kind" });

  try {
    const ref = await sha256hex(token);
    if (voided || Number(sub?.notificationType) === SUBSCRIPTION_REVOKED) {
      const known = await revoke(ref);
      return answer(200, { revoked: known });
    }
    const row = await owner(ref);
    if (!row) return answer(200, { ignored: "unknown_purchase" });
    const purchase = await readPurchase(row.product, token);
    if (purchase.status !== "known") return answer(200, { ignored: purchase.status });
    await record(row.owner, ref, purchase);
    return answer(200, { recorded: purchase.state });
  } catch (e) {
    if (e instanceof PlayError && e.status === 400) {
      // Play no longer knows the token (long expired): nothing to update.
      return answer(200, { ignored: e.code });
    }
    console.error("billing-play-rtdn failed", `${e}`);
    return answer(503, { error: "retry" });
  }
});
