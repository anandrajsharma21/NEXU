import {inventoryKey} from "../inventory/inventory.validation";
import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {calculateStock} from "../inventory/inventory.balance";
import {catalogueProduct} from "../inventory/inventory.catalogue";

export async function cancelSale(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) =>
        !["organizationId", "saleId", "reason"].includes(k)) ||
      typeof d.reason !== "string" || !d.reason.trim() ||
      d.reason.trim().length > 500) {
    throw new HttpsError("invalid-argument", "Invalid cancellation.");
  }
  const orgId = validateId(d.organizationId);
  const id = validateId(d.saleId);
  const org = db.collection("organizations").doc(orgId);
  const sale = org.collection("sales").doc(id);
  return db.runTransaction(async (tx) => {
    const [o, m, s] = await tx.getAll(
      org, org.collection("members").doc(uid), sale);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Cancellation denied.");
    }
    if (!s.exists || s.get("organizationId") !== orgId) {
      throw new HttpsError("not-found", "Sale unavailable.");
    }
    if (s.get("status") === "cancelled") return {success: true, id};
    if (s.get("status") !== "completed" ||
        s.get("hasReturns") === true ||
        s.get("financeStatus") !== "unposted" ||
        s.get("paymentMethod") !== "credit" ||
        (s.get("receivablePaidMinor") ?? 0) !== 0) {
      throw new HttpsError("failed-precondition",
        "Paid or posted sales require a verified refund workflow.");
    }
    if (s.get("invoiceId")) {
      throw new HttpsError("failed-precondition",
        "Linked invoice must be voided before cancellation.");
    }
    const raw = s.get("schemaVersion") === 2 ? s.get("lines") :
      [{productId: s.get("productId"), quantity: s.get("quantity")}];
    if (!Array.isArray(raw) || raw.length < 1 || raw.length > 50) {
      throw new HttpsError("failed-precondition", "Invalid sale lines.");
    }
    const lines = raw.map((l) => ({
      productId: validateId(l.productId), quantity: l.quantity,
    }));
    if (new Set(lines.map((l) => l.productId)).size !== lines.length) {
      throw new HttpsError("failed-precondition", "Duplicate sale lines.");
    }
    const products = await tx.getAll(...lines.map((l) =>
      org.collection("products").doc(l.productId)));
    const prepared = products.map((p, i) => {
      if (!p.exists || p.get("organizationId") !== orgId ||
          p.get("isArchived") !== false || p.get("schemaVersion") !== 1) {
        throw new HttpsError("failed-precondition", "Product unavailable.");
      }
      const {productId, quantity} = lines[i];
      const before = p.get("stockQuantity");
      const after = calculateStock(before, quantity, "stockIn");
      const version = p.get("version");
      if (!Number.isSafeInteger(version) || version < 1 ||
          version >= Number.MAX_SAFE_INTEGER ||
          !Number.isSafeInteger(after * p.get("purchasePriceMinor"))) {
        throw new HttpsError("failed-precondition", "Product limits exceeded.");
      }
      return {p, productId, quantity, before, after, version};
    });
    const now = FieldValue.serverTimestamp();
    for (const {p, productId, quantity, before, after, version} of prepared) {
      tx.update(p.ref, {stockQuantity: after, version: version + 1,
        updatedAt: now});
      tx.set(org.collection("productCatalogue").doc(productId),
        catalogueProduct({...p.data(), stockQuantity: after,
          version: version + 1}));
      const movementId = s.get("schemaVersion") === 2 ?
        inventoryKey(["cancel", id, productId]) : "cancel_" + id;
      tx.create(org.collection("stock_movements").doc(movementId),
        {organizationId: orgId, productId, type: "stockIn", quantity,
          balanceBefore: before, balanceAfter: after, reason: d.reason.trim(),
          createdBy: uid, createdAt: now});
    }
    tx.update(sale, {status: "cancelled", cancelledBy: uid,
      cancelledAt: now, cancellationReason: d.reason.trim(),
      receivableStatus: "cancelled", receivableOutstandingMinor: 0,
      receivablePaidMinor: 0});
    return {success: true, id};
  });
}
