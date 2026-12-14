import {catalogueProduct} from "./inventory.catalogue";
import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {inventoryKey, normalizeProduct} from "./inventory.validation";

export async function createProduct(request: CallableRequest) {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in first.");
  }
  if (request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verify your email first.");
  }
  const uid = validateId(request.auth.uid);
  const data = request.data;
  const allowed = ["organizationId", "productId", "requestId", "product"];
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).some((key) => !allowed.includes(key))) {
    throw new HttpsError("invalid-argument", "Invalid product request.");
  }
  const orgId = validateId(data.organizationId);
  const id = validateId(data.productId);
  const requestId = validateId(data.requestId);
  const fields = normalizeProduct(data.product);
  const fingerprint = inventoryKey([uid, "createProduct", id, fields]);
  const org = db.collection("organizations").doc(orgId);
  const product = org.collection("products").doc(id);
  const sku = org.collection("inventorySkuKeys").doc(inventoryKey(fields.sku));
  const receipt = org.collection("inventoryAuditLogs")
    .doc(inventoryKey([uid, requestId]));
  const limit = org.collection("inventoryWriteLimits").doc(uid);
  const category = fields.categoryId === null ? null :
    org.collection("categories").doc(fields.categoryId);
  return db.runTransaction(async (tx) => {
    const [o, m, old, reserved, prior, usage] = await tx.getAll(
      org, org.collection("members").doc(uid), product, sku, receipt, limit);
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
      return {success: true, id, version: 1};
    }
    if (old.exists || reserved.exists) {
      throw new HttpsError("already-exists", "Product ID or SKU exists.");
    }
    if (category) {
      const c = await tx.get(category);
      if (!c.exists || c.get("organizationId") !== orgId ||
          c.get("isArchived") !== false) {
        throw new HttpsError("failed-precondition", "Category unavailable.");
      }
    }
    const window = Math.floor(Date.now() / 60000);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
      throw new HttpsError("resource-exhausted", "Try again later.");
    }
    const now = FieldValue.serverTimestamp();
    tx.create(product, {...fields, organizationId: orgId, stockQuantity: 0,
      isArchived: false, schemaVersion: 1, version: 1,
      createdBy: uid, createdAt: now, updatedAt: now});
    tx.create(org.collection("productCatalogue").doc(id),
      catalogueProduct({...fields, organizationId: orgId, stockQuantity: 0,
        isArchived: false, version: 1}));
    tx.create(sku, {productId: id, sku: fields.sku, organizationId: orgId});
    tx.create(receipt, {fingerprint, organizationId: orgId, productId: id,
      action: "createProduct", createdBy: uid, createdAt: now, version: 1});
    tx.set(limit, {window, count: count + 1});
    return {success: true, id, version: 1};
  });
}
