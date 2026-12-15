import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {calculateBalance} from "../finance/finance.balance";
import {FinancePaths, validateId} from "../finance/finance.paths";
import {inventoryKey} from "../inventory/inventory.validation";

export async function postSalesFinance(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "sourceId",
        "accountId", "kind"].includes(k)) ||
      !["sale", "refund"].includes(d.kind)) {
    throw new HttpsError("invalid-argument", "Invalid posting.");
  }
  const orgId = validateId(d.organizationId);
  const sourceId = validateId(d.sourceId);
  const accountId = validateId(d.accountId);
  const refund = d.kind === "refund";
  const id = "sales-" + inventoryKey([d.kind, sourceId]);
  const org = db.collection("organizations").doc(orgId);
  const source = org.collection(refund ? "saleReturns" : "sales").doc(sourceId);
  const account = db.doc(FinancePaths.account(orgId, accountId));
  const entry = db.doc(FinancePaths.transaction(orgId, id));
  return db.runTransaction(async (tx) => {
    const [o, m, s, a, e] = await tx.getAll(org,
      org.collection("members").doc(uid), source, account, entry);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Posting denied.");
    }
    if (!s.exists || s.get("organizationId") !== orgId) {
      throw new HttpsError("not-found", "Source unavailable.");
    }
    if (s.get("financeStatus") === "posted" && e.exists &&
        e.get("accountId") === accountId && e.get("sourceId") === sourceId &&
        e.get("sourceModule") === (refund ? "salesRefund" : "sales")) {
      return {success: true, id};
    }
    if (s.get("financeStatus") === "notRequired" &&
        s.get(refund ? "amountMinor" : "totalMinor") === 0) {
      return {success: true, id: sourceId};
    }
    if (e.exists || s.get("financeStatus") !== "unposted" ||
        (refund ? s.get("refundStatus") !== "externallyConfirmed" :
          s.get("status") !== "completed" ||
          s.get("paymentMethod") === "credit")) {
      throw new HttpsError("failed-precondition", "Source not eligible.");
    }
    if (refund) {
      const sale = await tx.get(org.collection("sales").doc(
        validateId(s.get("saleId"))));
      if (sale.get("financeStatus") !== "posted") {
        throw new HttpsError("failed-precondition",
          "Post original sale first.");
      }
    }
    if (!a.exists || a.get("organizationId") !== orgId ||
        a.get("currency") !== "INR" || a.get("isArchived") !== false ||
        !["cash", "bank", "upi", "wallet"].includes(a.get("type"))) {
      throw new HttpsError("failed-precondition", "Account unavailable.");
    }
    const amountMinor = refund ? s.get("refundMinor") ?? s.get("amountMinor") :
      s.get("totalMinor");
    if (amountMinor === 0) {
      tx.update(source, {financeStatus: "notRequired",
        financePostedBy: uid, financePostedAt: FieldValue.serverTimestamp()});
      return {success: true, id: sourceId};
    }
    const type = refund ? "expense" : "income";
    const balance = calculateBalance({type, amountMinor,
      sourceBalanceMinor: a.get("currentBalanceMinor")});
    const now = FieldValue.serverTimestamp();
    tx.update(account, {currentBalanceMinor: balance.sourceBalanceMinor,
      updatedAt: now});
    tx.create(entry, {organizationId: orgId, accountId,
      destinationAccountId: null, categoryId: null, type, amountMinor,
      currency: "INR", title: refund ? "Sales refund" : "Sales receipt",
      description: null,
      referenceNumber: refund ? s.get("paymentReference") : null,
      transactionDate: now, status: "completed",
      sourceModule: refund ? "salesRefund" : "sales", sourceId,
      createdBy: uid, createdAt: now, updatedAt: now});
    tx.update(source, {financeStatus: "posted", financeTransactionId: id,
      financeAccountId: accountId, financePostedBy: uid, financePostedAt: now});
    return {success: true, id};
  });
}
