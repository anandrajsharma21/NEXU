import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {FinancePaths, validateId} from "../finance/finance.paths";
import {calculateBalance} from "../finance/finance.balance";
import {inventoryKey} from "../inventory/inventory.validation";
import {settlementClosure, settlementId} from "./purchase.settlementRecovery";

export async function paySupplier(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "purchaseId", "accountId",
        "requestId", "amountMinor", "reference"].includes(k)) ||
      !Number.isSafeInteger(d.amountMinor) || d.amountMinor <= 0 ||
      typeof d.reference !== "string" || !d.reference.trim() ||
      d.reference.trim().length > 200) {
    throw new HttpsError("invalid-argument", "Invalid collection.");
  }
  const orgId = validateId(d.organizationId);
  const purchaseId = validateId(d.purchaseId);
  const accountId = validateId(d.accountId);
  const id = settlementId("payment", uid, validateId(d.requestId));
  const fingerprint = inventoryKey([purchaseId, accountId, d.amountMinor,
    d.reference.trim()]);
  const org = db.collection("organizations").doc(orgId);
  const sale = org.collection("purchases").doc(purchaseId);
  const account = db.doc(FinancePaths.account(orgId, accountId));
  const entry = db.doc(FinancePaths.transaction(orgId, id));
  const closure = settlementClosure(orgId, id);
  return db.runTransaction(async (tx) => {
    const [o, m, s, a, e, closed] = await tx.getAll(org,
      org.collection("members").doc(uid), sale, account, entry, closure);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Payment denied.");
    }
    if (e.exists) {
      if (e.get("sourceModule") !== "purchasePayment" ||
          e.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id};
    }
    if (closed.exists) {
      throw new HttpsError("failed-precondition", "Settlement attempt closed.");
    }
    if (!s.exists || s.get("organizationId") !== orgId ||
        s.get("status") !== "received") {
      throw new HttpsError("failed-precondition", "Purchase unavailable.");
    }
    const original = s.get("totalMinor") - (s.get("returnedMinor") ?? 0);
    const refundDue = s.get("refundDueMinor") ?? 0;
    const refunded = s.get("refundedMinor") ?? 0;
    const paid = s.get("paidMinor") ?? 0;
    const outstanding = s.get("outstandingMinor") ?? original;
    if (![original, paid, outstanding, refundDue, refunded]
      .every((v) => Number.isSafeInteger(v) && v >= 0) ||
        BigInt(paid) + BigInt(outstanding) !==
          BigInt(original) + BigInt(refundDue) + BigInt(refunded) ||
        d.amountMinor > outstanding) {
      throw new HttpsError("failed-precondition",
        "Invalid outstanding amount.");
    }
    if (!a.exists || a.get("organizationId") !== orgId ||
        a.get("currency") !== "INR" || a.get("isArchived") !== false ||
        !["cash", "bank", "upi", "wallet"].includes(a.get("type"))) {
      throw new HttpsError("failed-precondition", "Account unavailable.");
    }
    const balance = calculateBalance({type: "expense",
      amountMinor: d.amountMinor,
      sourceBalanceMinor: a.get("currentBalanceMinor")});
    const remaining = outstanding - d.amountMinor;
    const now = FieldValue.serverTimestamp();
    tx.update(account, {currentBalanceMinor: balance.sourceBalanceMinor,
      updatedAt: now});
    tx.create(entry, {organizationId: orgId, accountId,
      destinationAccountId: null, categoryId: null, type: "expense",
      amountMinor: d.amountMinor, currency: "INR", title: "Supplier payment",
      description: null, referenceNumber: d.reference.trim(),
      transactionDate: now, status: "completed",
      sourceModule: "purchasePayment",
      sourceId: purchaseId, fingerprint, createdBy: uid,
      createdAt: now, updatedAt: now});
    tx.update(sale, {paidMinor: paid + d.amountMinor,
      outstandingMinor: remaining,
      financeStatus: remaining === 0 ? "posted" : "partiallyPosted",
      updatedAt: now});
    return {success: true, id};
  });
}
