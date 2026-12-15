import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";

export async function voidInvoice(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "invoiceId",
        "reason"].includes(k)) || typeof d.reason !== "string" ||
      !d.reason.trim() || d.reason.trim().length > 500) {
    throw new HttpsError("invalid-argument", "Invalid void request.");
  }
  const orgId = validateId(d.organizationId);
  const id = validateId(d.invoiceId);
  const org = db.collection("organizations").doc(orgId);
  const invoice = org.collection("invoices").doc(id);
  return db.runTransaction(async (tx) => {
    const [o, m, i] = await tx.getAll(
      org, org.collection("members").doc(uid), invoice);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Invoice void denied.");
    }
    if (!i.exists || i.get("organizationId") !== orgId) {
      throw new HttpsError("not-found", "Invoice unavailable.");
    }
    if (i.get("status") === "void") return {success: true, id};
    if (i.get("status") !== "draft") {
      throw new HttpsError("failed-precondition", "Only drafts may be voided.");
    }
    const sale = org.collection("sales").doc(validateId(i.get("saleId")));
    const s = await tx.get(sale);
    if (!s.exists || s.get("organizationId") !== orgId ||
        s.get("invoiceId") !== id) {
      throw new HttpsError("failed-precondition", "Invoice link mismatch.");
    }
    tx.update(invoice, {status: "void", voidedBy: uid,
      voidedAt: FieldValue.serverTimestamp(), voidReason: d.reason.trim()});
    tx.update(sale, {invoiceId: FieldValue.delete(), lastVoidInvoiceId: id});
    return {success: true, id};
  });
}
