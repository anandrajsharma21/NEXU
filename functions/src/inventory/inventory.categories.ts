import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {inventoryKey} from "./inventory.validation";

export async function mutateCategory(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      !["create", "edit", "archive"].includes(d.action)) {
    throw new HttpsError("invalid-argument", "Invalid category request.");
  }
  const create = d.action === "create";
  const archive = d.action === "archive";
  const keys = ["organizationId", "categoryId", "requestId", "action",
    ...(archive ? [] : ["name"]), ...(create ? [] : ["expectedVersion"])];
  if (Object.keys(d).some((key) => !keys.includes(key)) ||
      (!archive && (typeof d.name !== "string" || !d.name.trim() ||
        d.name.trim().length > 100)) ||
      (!create && (!Number.isSafeInteger(d.expectedVersion) ||
        d.expectedVersion < 1 ||
        d.expectedVersion >= Number.MAX_SAFE_INTEGER))) {
    throw new HttpsError("invalid-argument", "Invalid category details.");
  }
  const orgId = validateId(d.organizationId);
  const id = validateId(d.categoryId);
  const requestId = validateId(d.requestId);
  const name = archive ? null : d.name.trim();
  const fingerprint = inventoryKey(
    [uid, "category", d.action, id, name, d.expectedVersion ?? null]);
  const org = db.collection("organizations").doc(orgId);
  const target = org.collection("categories").doc(id);
  const receipt = org.collection("inventoryAuditLogs")
    .doc(inventoryKey([uid, requestId]));
  const limit = org.collection("inventoryWriteLimits").doc(uid);
  return db.runTransaction(async (tx) => {
    const [o, m, old, prior, usage] = await tx.getAll(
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
    if (create ? old.exists : (!old.exists ||
        old.get("organizationId") !== orgId ||
        old.get("isArchived") !== false ||
        old.get("version") !== d.expectedVersion)) {
      throw new HttpsError("aborted", "Category changed. Refresh and retry.");
    }
    if (archive) {
      const products = await tx.get(org.collection("products")
        .where("categoryId", "==", id));
      if (products.docs.some((p) => p.get("isArchived") !== true)) {
        throw new HttpsError("failed-precondition", "Category is in use.");
      }
    }
    const window = Math.floor(Date.now() / 60000);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
      throw new HttpsError("resource-exhausted", "Try again later.");
    }
    const now = FieldValue.serverTimestamp();
    const version = create ? 1 : d.expectedVersion + 1;
    if (create) {
      tx.create(target, {organizationId: orgId, name, isArchived: false,
        version, schemaVersion: 1, createdBy: uid,
        createdAt: now, updatedAt: now});
    } else {
      tx.update(target, {...(archive ? {isArchived: true} : {name}),
        version, updatedAt: now});
    }
    tx.create(receipt, {fingerprint, organizationId: orgId, categoryId: id,
      action: d.action, version, createdBy: uid, createdAt: now});
    tx.set(limit, {window, count: count + 1});
    return {success: true, id, version};
  });
}
