// Centsy Play real-time developer notifications (M6.3, ADR-057).
//
// Google Play publishes a notification to a Pub/Sub topic whenever a
// purchase changes; a push subscription with authentication posts it here:
//   POST /functions/v1/billing-play-rtdn
//   Authorization: Bearer <Google-signed token> (_shared/google_push.ts)
// The token replaced a secret in the URL (M7.6, finding F3), which access
// logs could keep.
//
// A notification is only a hint. For a subscription or a one-time product
// the function reads the purchase from Play again and records what Play
// says now (renewed, canceled, in grace, on hold, expired, revoked), so a
// forged notification can at most cause a re-read. A voided purchase
// (refund or chargeback) is revoked. Purchases no account has recorded yet
// are left alone: the app reports them when it sees them. The exception
// is a subscription that replaces a recorded one (a monthly/yearly switch,
// M6.5): it is recorded for the same account.
//
// Answers 200 when handled or ignored (Pub/Sub stops sending it) and 5xx
// when it should be sent again (Play or the database failed).

import {
  acknowledge,
  answer,
  catalog,
  configured,
  owner,
  PlayError,
  playPackage,
  readPurchase,
  record,
  revoke,
  sha256hex,
} from "../_shared/play.ts";
import { pushAccount, pushAudience, signedPush } from "../_shared/google_push.ts";

// Play's subscription notification types that end a purchase for good.
const SUBSCRIPTION_REVOKED = 12;

// A subscription no account has recorded may replace one that is: a
// switch between monthly and yearly (M6.5) gives a new purchase, which
// Play links to the old one. A switch to monthly takes effect at the
// renewal, perhaps with the app closed, so the new purchase is recorded
// here for the old one's account and acknowledged (Play refunds it after
// three days otherwise). One made for another account is left alone.
async function replacement(token: string, ref: string, product: string): Promise<Response> {
  if (catalog[product]?.kind !== "subscription") {
    return answer(200, { ignored: "unknown_purchase" });
  }
  const purchase = await readPurchase(product, token);
  const old = purchase.linked ? await owner(await sha256hex(purchase.linked)) : null;
  if (!old) return answer(200, { ignored: "unknown_purchase" });
  if (purchase.accountRef !== null && purchase.accountRef !== await sha256hex(old.owner)) {
    return answer(200, { ignored: "other_account" });
  }
  if (purchase.status !== "known") return answer(200, { ignored: purchase.status });
  await record(old.owner, ref, purchase);
  if (!purchase.acknowledged && purchase.revoked === null) {
    // The app acknowledges too when it sees the purchase.
    await acknowledge(purchase, token).catch((e) => console.error("acknowledge failed", `${e}`));
  }
  return answer(200, { recorded: purchase.state, replaced: true });
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return answer(405, { error: "method" });
  if (!configured || !pushAccount || !pushAudience) {
    return answer(503, { error: "not_configured" });
  }
  let signed: boolean;
  try {
    signed = await signedPush(request);
  } catch (e) {
    console.error("google certs failed", `${e}`);
    return answer(503, { error: "retry" });
  }
  if (!signed) return answer(401, { error: "forbidden" });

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
    if (!row) {
      if (!sub) return answer(200, { ignored: "unknown_purchase" });
      return await replacement(token, ref, String(sub.subscriptionId ?? ""));
    }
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
