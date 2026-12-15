import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";

export async function confirmRefund(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "returnId",
        "paymentReference"].includes(k)) ||
      typeof d.paymentReference !== "string" ||
      !d.paymentReference.trim() || d.paymentReference.trim().length > 200) {
    throw new HttpsError("invalid-argument", "Invalid refund confirmation.");
  }
  const orgId = validateId(d.organizationId);
  const id = validateId(d.returnId);
  const reference = d.paymentReference.trim();
  const org = db.collection("organizations").doc(orgId);
  const receipt = org.collection("saleReturns").doc(id);
  return db.runTransaction(async (tx) => {
    const [o, m, r] = await tx.getAll(
      org, org.collection("members").doc(uid), receipt);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Refund confirmation denied.");
    }
    if (!r.exists || r.get("organizationId") !== orgId) {
      throw new HttpsError("not-found", "Return unavailable.");
    }
    if (r.get("refundStatus") === "externallyConfirmed") {
      if (r.get("paymentReference") !== reference) {
        throw new HttpsError("already-exists", "Refund already confirmed.");
      }
      return {success: true, id};
    }
    const amount = r.get("refundMinor") ?? r.get("amountMinor");
    if (r.get("refundStatus") !== "pending" ||
        !Number.isSafeInteger(amount) || amount < 0 ||
        (r.get("refundMinor") !== undefined && amount === 0)) {
      throw new HttpsError("failed-precondition", "Refund unavailable.");
    }
    tx.update(receipt, {refundStatus: "externallyConfirmed",
      paymentReference: reference, confirmedBy: uid,
      confirmedAt: FieldValue.serverTimestamp(), financeStatus: "unposted"});
    return {success: true, id};
  });
}
