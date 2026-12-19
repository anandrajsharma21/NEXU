import {
  DocumentSnapshot, FieldPath, FieldValue, Timestamp, Transaction,
} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {digest, financeActor} from "../finance/finance.operations";
import {validateId} from "../finance/finance.paths";
import {requireInteger, requireObject} from "../finance/finance.validation";

function isOwner(org: DocumentSnapshot, member: DocumentSnapshot, uid: string) {
  return org.get("ownerId") === uid && member.get("role") === "owner" &&
    member.get("status") === "active" && member.get("userId") === uid &&
    member.get("organizationId") === org.id;
}

function lifecycleRevision(snapshot: DocumentSnapshot) {
  const revision = snapshot.get("revision") ?? 0;
  if (!Number.isSafeInteger(revision) || revision < 0) {
    throw new HttpsError("failed-precondition",
      "Workspace revision unavailable.");
  }
  return revision as number;
}

async function readLifecycle(tx: Transaction, id: string, uid: string) {
  const org = db.collection("organizations").doc(id);
  const lifecycle = org.collection("workspaceLifecycle").doc("current");
  const [organization, member, state] = await tx.getAll(
    org, org.collection("members").doc(uid), lifecycle);
  if (!isOwner(organization, member, uid)) {
    throw new HttpsError("permission-denied",
      "Workspace owner access required.");
  }
  const status = organization.get("status");
  if (status !== "active" && status !== "archived") {
    throw new HttpsError("failed-precondition",
      "Workspace status cannot be changed.");
  }
  return {org, lifecycle, status, revision: lifecycleRevision(state)};
}

export async function getWorkspaceLifecycle(request: CallableRequest) {
  const uid = financeActor(request);
  const id = validateId(request.data?.organizationId);
  return db.runTransaction(async (tx) => {
    const {status, revision} = await readLifecycle(tx, id, uid);
    return {status, revision};
  }, {readOnly: true});
}

export async function listArchivedWorkspaces(request: CallableRequest) {
  const uid = financeActor(request);
  const after = request.data?.after == null ?
    null : validateId(request.data.after);
  return db.runTransaction(async (tx) => {
    const query = db.collection("organizations")
      .where("ownerId", "==", uid).where("status", "==", "archived")
      .orderBy(FieldPath.documentId());
    const result = await tx.get((after ? query.startAfter(after) : query)
      .limit(26));
    const page = result.docs.slice(0, 25);
    const details = page.length ? await tx.getAll(...page.flatMap((org) => [
      org.ref.collection("members").doc(uid),
      org.ref.collection("workspaceLifecycle").doc("current"),
    ])) : [];
    return {
      entries: page.flatMap((org, index) => {
        if (!isOwner(org, details[index * 2], uid)) return [];
        const name = org.get("name");
        return [{
          id: org.id,
          name: typeof name === "string" && name.trim() ?
            name.trim().slice(0, 100) : "Archived workspace",
          revision: lifecycleRevision(details[index * 2 + 1]),
        }];
      }),
      next: result.size > 25 ? page[page.length - 1].id : null,
    };
  }, {readOnly: true});
}

export async function setWorkspaceArchived(request: CallableRequest) {
  const uid = financeActor(request);
  const data = requireObject(request.data);
  const id = validateId(data.organizationId);
  const expected = requireInteger(data.revision, "workspace revision",
    0, Number.MAX_SAFE_INTEGER - 1);
  if (typeof data.archived !== "boolean") {
    throw new HttpsError("invalid-argument", "Choose archive or restore.");
  }
  const target = data.archived ? "archived" : "active";
  return db.runTransaction(async (tx) => {
    const {org, lifecycle, status, revision} = await readLifecycle(tx, id, uid);
    if (status === target &&
        (revision === expected || revision === expected + 1)) {
      return {status, revision};
    }
    if (revision !== expected) {
      throw new HttpsError("aborted",
        "Workspace changed. Refresh and try again.");
    }
    const now = FieldValue.serverTimestamp();
    const user = db.collection("users").doc(uid);
    const discovery = user.collection("memberships").doc(id);
    const reference = await tx.get(discovery);
    if (target === "archived") {
      const [profile, offer] = await tx.getAll(user,
        org.collection("ownershipTransfers").doc("current"));
      const expiresAt = offer.get("expiresAt");
      if (offer.get("state") === "pending" && expiresAt instanceof Timestamp &&
          expiresAt.toMillis() > Date.now()) {
        throw new HttpsError("failed-precondition",
          "Resolve the pending ownership offer before archiving.");
      }
      if (profile.get("defaultOrganizationId") === id) {
        tx.update(profile.ref, {defaultOrganizationId: null, updatedAt: now});
      }
    }
    tx.update(org, {status: target, updatedAt: now});
    tx.set(lifecycle, {revision: revision + 1});
    tx.set(discovery, {userId: uid, organizationId: id,
      createdAt: reference.get("createdAt") ?? now,
      lifecycleRevision: revision + 1}, {merge: true});
    tx.create(org.collection("audit_logs").doc(digest(["workspaceLifecycle",
      revision + 1])), {organizationId: id, operation: "workspaceLifecycle",
      priorStatus: status, status: target, revision: revision + 1,
      createdBy: uid, createdAt: now});
    return {status: target, revision: revision + 1};
  });
}
