import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {inventoryKey} from "../inventory/inventory.validation";
import {catalogueProduct} from "../inventory/inventory.catalogue";
import {calculateStock} from "../inventory/inventory.balance";
import {saleTotals} from "./sales.totals";

export async function createSale(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  const keys = ["organizationId", "requestId", "productId", "customerId",
    "quantity", "discountMinor", "taxBasisPoints", "paymentMethod"];
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((key) => !keys.includes(key)) ||
      !["cash", "upi", "bank", "credit"].includes(d.paymentMethod)) {
    throw new HttpsError("invalid-argument", "Invalid sale request.");
  }
  const orgId = validateId(d.organizationId);
  const productId = validateId(d.productId);
  const requestId = validateId(d.requestId);
  const customerId = d.customerId == null ? null : validateId(d.customerId);
  if (d.paymentMethod === "credit" && !customerId) {
    throw new HttpsError("invalid-argument", "Credit requires a customer.");
  }
  const id = inventoryKey([uid, requestId]);
  const fingerprint = inventoryKey([productId, customerId, d.quantity,
    d.discountMinor, d.taxBasisPoints, d.paymentMethod]);
  const org = db.collection("organizations").doc(orgId);
  const product = org.collection("products").doc(productId);
  const sale = org.collection("sales").doc(id);
  const limit = org.collection("salesWriteLimits").doc(uid);
  return db.runTransaction(async (tx) => {
    const [o, m, p, prior, usage] = await tx.getAll(
      org, org.collection("members").doc(uid), product, sale, limit);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin", "manager", "employee"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid) ||
        (role === "employee" && d.discountMinor !== 0)) {
      throw new HttpsError("permission-denied", "Sales access required.");
    }
    if (prior.exists) {
      if (prior.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id};
    }
    if (!p.exists || p.get("organizationId") !== orgId ||
        p.get("isArchived") !== false || p.get("schemaVersion") !== 1) {
      throw new HttpsError("failed-precondition", "Product unavailable.");
    }
    if (customerId) {
      const c = await tx.get(org.collection("customers").doc(customerId));
      if (!c.exists || c.get("organizationId") !== orgId ||
          c.get("isArchived") !== false) {
        throw new HttpsError("failed-precondition", "Customer unavailable.");
      }
    }
    const before = p.get("stockQuantity");
    const after = calculateStock(before, d.quantity, "stockOut");
    const version = p.get("version");
    if (!Number.isSafeInteger(version) || version < 1 ||
        version >= Number.MAX_SAFE_INTEGER) {
      throw new HttpsError("failed-precondition", "Invalid product version.");
    }
    const price = p.get("sellingPriceMinor");
    const totals = saleTotals(d.quantity, price, d.discountMinor,
      d.taxBasisPoints);
    const window = Math.floor(Date.now() / 60000);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
      throw new HttpsError("resource-exhausted", "Try again later.");
    }
    const now = FieldValue.serverTimestamp();
    tx.create(sale, {organizationId: orgId, productId, customerId,
      productName: p.get("name"), quantity: d.quantity,
      unitPriceMinor: price, discountMinor: d.discountMinor,
      taxBasisPoints: d.taxBasisPoints, ...totals,
      paymentMethod: d.paymentMethod, status: "completed",
      financeStatus: "unposted", fingerprint, createdBy: uid,
      createdAt: now, schemaVersion: 1});
    tx.update(product, {stockQuantity: after, version: version + 1,
      updatedAt: now});
    tx.set(org.collection("productCatalogue").doc(productId),
      catalogueProduct({...p.data(), stockQuantity: after,
        version: version + 1}));
    tx.create(org.collection("stock_movements").doc("sale_" + id),
      {organizationId: orgId, productId, type: "stockOut",
        quantity: d.quantity, balanceBefore: before, balanceAfter: after,
        reason: "Sale " + id, createdBy: uid, createdAt: now});
    tx.set(limit, {window, count: count + 1});
    return {success: true, id};
  });
}
