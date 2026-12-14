import {catalogueProduct} from "./inventory.catalogue";
import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {calculateStock} from "./inventory.balance";
import {inventoryKey} from "./inventory.validation";

export async function adjustStock(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  const keys = ["organizationId", "productId", "requestId",
    "type", "quantity", "reason"];
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((key) => !keys.includes(key)) ||
      !["stockIn", "stockOut"].includes(d.type) ||
      !Number.isSafeInteger(d.quantity) || d.quantity <= 0 ||
      typeof d.reason !== "string" || !d.reason.trim() ||
      d.reason.trim().length > 500) {
    throw new HttpsError("invalid-argument", "Invalid stock request.");
  }
  const orgId = validateId(d.organizationId);
  const id = validateId(d.productId);
  const requestId = validateId(d.requestId);
  const org = db.collection("organizations").doc(orgId);
  const product = org.collection("products").doc(id);
  const key = inventoryKey([uid, requestId]);
  const receipt = org.collection("inventoryAuditLogs").doc(key);
  const movement = org.collection("stock_movements").doc(key);
  const limit = org.collection("inventoryWriteLimits").doc(uid);
  const reason = d.reason.trim();
  const fingerprint = inventoryKey(
    [uid, "adjustStock", id, d.type, d.quantity, reason]);
  return db.runTransaction(async (tx) => {
    const [o, m, p, prior, usage] = await tx.getAll(
      org, org.collection("members").doc(uid), product, receipt, limit);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin", "manager"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Inventory access required.");
    }
    if (prior.exists) {
      if (prior.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id: key, balanceAfter: prior.get("balanceAfter")};
    }
    if (!p.exists || p.get("organizationId") !== orgId ||
        p.get("isArchived") !== false || p.get("schemaVersion") !== 1) {
      throw new HttpsError("failed-precondition", "Product unavailable.");
    }
    const before = p.get("stockQuantity");
    const after = calculateStock(before, d.quantity, d.type);
    const version = p.get("version");
    if (!Number.isSafeInteger(version) || version < 1 ||
        version >= Number.MAX_SAFE_INTEGER ||
        !Number.isSafeInteger(after * p.get("purchasePriceMinor"))) {
      throw new HttpsError("failed-precondition", "Product limits exceeded.");
    }
    const window = Math.floor(Date.now() / 60000);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
      throw new HttpsError("resource-exhausted", "Try again later.");
    }
    const now = FieldValue.serverTimestamp();
    tx.update(product, {stockQuantity: after, updatedAt: now,
      version: version + 1});
    tx.set(org.collection("productCatalogue").doc(id),
      catalogueProduct({...p.data(), stockQuantity: after,
        version: version + 1}));
    tx.create(movement, {organizationId: orgId, productId: id,
      type: d.type, quantity: d.quantity, balanceBefore: before,
      balanceAfter: after, reason, createdBy: uid, createdAt: now});
    tx.create(receipt, {fingerprint, organizationId: orgId, productId: id,
      action: "adjustStock", balanceAfter: after, createdBy: uid,
      createdAt: now});
    tx.set(limit, {window, count: count + 1});
    return {success: true, id: key, balanceAfter: after};
  });
}
