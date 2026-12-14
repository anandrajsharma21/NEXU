import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {inventoryKey} from "../inventory/inventory.validation";
import {calculateStock} from "../inventory/inventory.balance";
import {catalogueProduct} from "../inventory/inventory.catalogue";
import {returnEntitlement} from "../sales/sales.returnTotals";

export async function returnPurchase(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "purchaseId",
        "productId", "quantity", "requestId", "reason"].includes(k)) ||
      !Number.isSafeInteger(d.quantity) || d.quantity <= 0 ||
      typeof d.reason !== "string" || !d.reason.trim() ||
      d.reason.length > 500) {
    throw new HttpsError("invalid-argument", "Invalid return.");
  }
  const orgId = validateId(d.organizationId);
  const purchaseId = validateId(d.purchaseId);
  const productId = validateId(d.productId);
  const id = inventoryKey([uid, validateId(d.requestId)]);
  const fingerprint = inventoryKey([purchaseId, productId,
    d.quantity, d.reason.trim()]);
  const org = db.collection("organizations").doc(orgId);
  const purchase = org.collection("purchases").doc(purchaseId);
  const product = org.collection("products").doc(productId);
  const receipt = org.collection("purchaseReturns").doc(id);
  const tally = purchase.collection("returnedLines").doc(productId);
  return db.runTransaction(async (tx) => {
    const [o, m, p, item, prior, t] = await tx.getAll(org,
      org.collection("members").doc(uid), purchase, product, receipt, tally);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Return denied.");
    }
    if (prior.exists) {
      if (prior.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id};
    }
    if (p.get("organizationId") !== orgId ||
        p.get("status") !== "received" ||
        item.get("organizationId") !== orgId ||
        item.get("isArchived") !== false || item.get("schemaVersion") !== 1) {
      throw new HttpsError("failed-precondition",
        "Only received purchases with active products can be returned.");
    }
    const lines = p.get("lines");
    const line = Array.isArray(lines) ?
      lines.find((l) => l.productId === productId) : null;
    if (!line) {
      throw new HttpsError("failed-precondition", "Line unavailable.");
    }
    const returned = t.get("quantity") ?? 0;
    const amount = returnEntitlement(line.totalMinor, line.quantity,
      returned, d.quantity);
    const outstanding = p.get("outstandingMinor");
    const paid = p.get("paidMinor");
    const total = p.get("totalMinor");
    const previousReturns = p.get("returnedMinor") ?? 0;
    const refundDue = p.get("refundDueMinor") ?? 0;
    const refunded = p.get("refundedMinor") ?? 0;
    const version = item.get("version");
    if (![outstanding, paid, total, previousReturns, refundDue, refunded]
      .every((v) => Number.isSafeInteger(v) && v >= 0) ||
        BigInt(paid) + BigInt(outstanding) !==
          BigInt(total) - BigInt(previousReturns) + BigInt(refundDue) +
          BigInt(refunded) ||
        amount > total - previousReturns ||
        !Number.isSafeInteger(version) || version < 1 ||
        version >= Number.MAX_SAFE_INTEGER) {
      throw new HttpsError("failed-precondition", "Invalid purchase balance.");
    }
    const before = item.get("stockQuantity");
    const after = calculateStock(before, d.quantity, "stockOut");
    const now = FieldValue.serverTimestamp();
    tx.update(product, {stockQuantity: after, version: version + 1,
      updatedAt: now});
    tx.set(org.collection("productCatalogue").doc(productId),
      catalogueProduct({...item.data(), stockQuantity: after,
        version: version + 1}));
    tx.set(tally, {quantity: returned + d.quantity});
    const payableReduction = Math.min(outstanding, amount);
    const refund = amount - payableReduction;
    tx.update(purchase, {outstandingMinor: outstanding - payableReduction,
      refundDueMinor: FieldValue.increment(refund),
      returnedMinor: FieldValue.increment(amount), updatedAt: now});
    tx.create(receipt, {organizationId: orgId, purchaseId, productId,
      quantity: d.quantity, amountMinor: amount, fingerprint,
      payableReductionMinor: payableReduction, refundDueMinor: refund,
      reason: d.reason.trim(), createdBy: uid, createdAt: now});
    tx.create(org.collection("stock_movements").doc("purchase-return-" + id),
      {organizationId: orgId, productId, type: "stockOut",
        quantity: d.quantity, balanceBefore: before, balanceAfter: after,
        reason: "Purchase return " + purchaseId, createdBy: uid,
        createdAt: now});
    return {success: true, id};
  });
}
