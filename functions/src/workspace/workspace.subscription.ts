import {Timestamp} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {authorizeFinance, financeActor} from "../finance/finance.operations";
import {validateId} from "../finance/finance.paths";

export async function readSubscription(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  return db.runTransaction(async (tx) => {
    await authorizeFinance(tx, orgId, uid);
    const record = await tx.get(db.collection("subscriptions").doc(orgId));
    if (!record.exists) return {plan: "Basic", status: "active", features: []};
    const data = record.data()!;
    if (data.organizationId !== orgId || data.schemaVersion !== 1 ||
        typeof data.plan !== "string" || !data.plan.trim() ||
        !["active", "trial", "cancelled", "expired"].includes(data.status) ||
        !(data.validUntil instanceof Timestamp) ||
        !Array.isArray(data.features) || data.features.length > 100 ||
        !data.features.every((f) => typeof f === "string" &&
          /^[a-z][a-z0-9_]{0,63}$/.test(f))) {
      throw new HttpsError("failed-precondition", "Invalid subscription.");
    }
    const status = data.status === "cancelled" ? "cancelled" :
      data.validUntil.toMillis() <= Date.now() ? "expired" : data.status;
    const active = status === "active" || status === "trial";
    return {plan: data.plan, status, features: active ? data.features : []};
  }, {readOnly: true});
}
