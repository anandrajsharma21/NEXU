import {createHash} from "node:crypto";
import {FieldValue, Timestamp} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";

const limits = {
  name: 120, contactPerson: 120, email: 320, phone: 30,
  billingAddress: 1000, gstin: 15, notes: 2000,
};

type Action = "create" | "edit" | "archive";

function invalid(): never {
  throw new HttpsError("invalid-argument", "Invalid customer input.");
}

function hash(value: unknown): string {
  return createHash("sha256").update(JSON.stringify(value)).digest("hex");
}

export function normalizeCustomer(
  value: unknown
): Record<string, string | null> {
  if (!value || typeof value !== "object" || Array.isArray(value)) invalid();
  const data = value as Record<string, unknown>;
  if (Object.keys(data).some((key) =>
    !Object.prototype.hasOwnProperty.call(limits, key))) invalid();
  const result: Record<string, string | null> = {};
  for (const [key, max] of Object.entries(limits)) {
    const raw = data[key];
    if (raw != null && typeof raw !== "string") invalid();
    const normalized = typeof raw === "string" ? raw.trim() : "";
    if (normalized.length > max || (key === "name" && !normalized)) invalid();
    result[key] = normalized || null;
  }
  if (result.email &&
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(result.email)) invalid();
  if (result.gstin) {
    result.gstin = result.gstin.toUpperCase();
    const pattern = /^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$/;
    if (!pattern.test(result.gstin)) {
      invalid();
    }
  }
  return result;
}

export async function mutateCustomer(request: CallableRequest) {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  if (request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verify your email first.");
  }
  const uid = validateId(request.auth.uid);
  const data = request.data;
  if (!data || typeof data !== "object" || Array.isArray(data)) invalid();
  const action = data.action as Action;
  if (!["create", "edit", "archive"].includes(action)) invalid();
  const allowed = ["action", "organizationId", "customerId", "requestId",
    ...(action === "archive" ? [] : ["customer"]),
    ...(action === "create" ? [] : ["expectedVersion"])];
  if (Object.keys(data).some((key) => !allowed.includes(key))) invalid();
  const orgId = validateId(data.organizationId);
  const id = validateId(data.customerId);
  const requestId = validateId(data.requestId);
  const fields = action === "archive" ? null : normalizeCustomer(data.customer);
  const expected = action === "create" ? null : data.expectedVersion;
  if (action !== "create" &&
      (!Number.isSafeInteger(expected) || expected < 1)) invalid();
  const fingerprint = hash([uid, action, id, fields, expected]);
  const org = db.collection("organizations").doc(orgId);
  const target = org.collection("customers").doc(id);
  const receipt = org
    .collection("customerAuditLogs").doc(hash([uid, requestId]));
  const limit = org.collection("customerWriteLimits").doc(uid);
  return db.runTransaction(async (tx) => {
    const [o, m, old, prior, usage] = await tx.getAll(
      org, org.collection("members").doc(uid), target, receipt, limit);
    const role = m.get("role");
    const roles = action === "create" ?
      ["owner", "admin", "manager", "employee"] :
      action === "edit" ? ["owner", "admin", "manager"] : ["owner", "admin"];
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !roles.includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Customer access is required.");
    }
    if (prior.exists) {
      if (prior.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id, version: prior.get("version")};
    }
    const window = Math.floor(Date.now() / 60000);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
      throw new HttpsError("resource-exhausted", "Try again later.");
    }
    const now = FieldValue.serverTimestamp();
    let version = 1;
    if (action === "create") {
      if (old.exists) {
        throw new HttpsError("already-exists", "Customer exists.");
      }
      tx.create(target, {...fields, organizationId: orgId, createdBy: uid,
        createdAt: now, updatedAt: now, isArchived: false,
        schemaVersion: 1, version});
    } else {
      if (!old.exists || old.get("organizationId") !== orgId ||
          old.get("isArchived") !== false || old.get("schemaVersion") !== 1 ||
          !(old.get("createdAt") instanceof Timestamp)) {
        throw new HttpsError("failed-precondition", "Customer unavailable.");
      }
      if (old.get("version") !== expected ||
          expected >= Number.MAX_SAFE_INTEGER) {
        throw new HttpsError("aborted", "Customer changed. Refresh and retry.");
      }
      version = expected + 1;
      tx.update(target, {...fields,
        ...(action === "archive" ? {isArchived: true} : {}),
        updatedAt: now, version});
    }
    tx.set(limit, {window, count: count + 1});
    tx.create(receipt, {organizationId: orgId, customerId: id, action,
      createdBy: uid, createdAt: now, fingerprint, version});
    return {success: true, id, version};
  });
}
