import {catalogueProduct} from "./inventory.catalogue";
import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {inventoryKey, normalizeProduct} from "./inventory.validation";

async function mutate(request: CallableRequest, archive: boolean) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  const keys = ["organizationId", "productId", "requestId",
    "expectedVersion", ...(archive ? [] : ["product"])];
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((key) => !keys.includes(key)) ||
      !Number.isSafeInteger(d.expectedVersion) || d.expectedVersion < 1 ||
      d.expectedVersion >= Number.MAX_SAFE_INTEGER) {
    throw new HttpsError("invalid-argument", "Invalid product request.");
  }
  const orgId = validateId(d.organizationId);
  const id = validateId(d.productId);
  const requestId = validateId(d.requestId);
  const fields = archive ? null : normalizeProduct(d.product);
  const action = archive ? "archiveProduct" : "updateProduct";
  const fingerprint = inventoryKey(
    [uid, action, id, fields, d.expectedVersion]);
  const org = db.collection("organizations").doc(orgId);
  const target = org.collection("products").doc(id);
  const receipt = org.collection("inventoryAuditLogs")
    .doc(inventoryKey([uid, requestId]));
  const limit = org.collection("inventoryWriteLimits").doc(uid);
  return db.runTransaction(async (tx) => {
    const [o, m, p, prior, usage] = await tx.getAll(
      org, org.collection("members").doc(uid), target, receipt, limit);
    const role = m.get("role");
    const roles = archive ? ["owner", "admin"] : ["owner", "admin", "manager"];
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !roles.includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Inventory access required.");
    }
    if (prior.exists) {
      if (prior.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id, version: prior.get("version")};
    }
    if (!p.exists || p.get("organizationId") !== orgId ||
        p.get("isArchived") !== false || p.get("schemaVersion") !== 1 ||
        p.get("version") !== d.expectedVersion) {
      throw new HttpsError("aborted", "Product changed. Refresh and retry.");
    }
    const stock = p.get("stockQuantity");
    if (!Number.isSafeInteger(stock) || stock < 0 ||
        (archive && (stock !== 0 ||
          Object.keys(p.get("warehouseBalances") ?? {}).length > 0)) ||
        (fields && !Number.isSafeInteger(stock * fields.purchasePriceMinor))) {
      throw new HttpsError("failed-precondition", "Invalid stock balance.");
    }
    const window = Math.floor(Date.now() / 60000);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
      throw new HttpsError("resource-exhausted", "Try again later.");
    }
    const oldSku = p.get("sku");
    const skuKeys = org.collection("inventorySkuKeys");
    const oldKey = skuKeys.doc(inventoryKey(oldSku));
    const oldReservation = await tx.get(oldKey);
    if (oldReservation.get("productId") !== id) {
      throw new HttpsError("failed-precondition", "SKU reservation missing.");
    }
    const newKey = fields && fields.sku !== oldSku ?
      skuKeys.doc(inventoryKey(fields.sku)) : null;
    if (newKey && (await tx.get(newKey)).exists) {
      throw new HttpsError("already-exists", "SKU already exists.");
    }
    if (fields?.categoryId) {
      const c = await tx.get(
        org.collection("categories").doc(fields.categoryId));
      if (!c.exists || c.get("organizationId") !== orgId ||
          c.get("isArchived") !== false) {
        throw new HttpsError("failed-precondition", "Category unavailable.");
      }
    }
    const now = FieldValue.serverTimestamp();
    const version = d.expectedVersion + 1;
    if (newKey && fields) {
      tx.delete(oldKey);
      tx.create(newKey, {productId: id, sku: fields.sku,
        organizationId: orgId});
    }
    tx.update(target, {...fields, ...(archive ? {isArchived: true} : {}),
      version, updatedAt: now});
    tx.set(org.collection("productCatalogue").doc(id),
      catalogueProduct({...p.data(), ...fields,
        ...(archive ? {isArchived: true} : {}), version}));
    tx.create(receipt, {fingerprint, organizationId: orgId, productId: id,
      action, version, createdBy: uid, createdAt: now});
    tx.set(limit, {window, count: count + 1});
    return {success: true, id, version};
  });
}

export const updateProduct = (request: CallableRequest) =>
  mutate(request, false);
export const archiveProduct = (request: CallableRequest) =>
  mutate(request, true);
