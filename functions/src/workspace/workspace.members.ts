import {randomUUID} from "node:crypto";
import {
  FieldPath, FieldValue, Timestamp, Transaction,
} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {digest, financeActor} from "../finance/finance.operations";
import {validateId} from "../finance/finance.paths";
import {requireInteger, requireObject} from "../finance/finance.validation";

const memberRoles = ["admin", "manager", "employee"];

async function memberAccess(tx: Transaction, request: CallableRequest) {
  const uid = financeActor(request);
  const id = validateId(request.data?.organizationId);
  const org = db.collection("organizations").doc(id);
  const members = org.collection("members");
  const [organization, actor] = await tx.getAll(org, members.doc(uid));
  const ownerId = organization.get("ownerId");
  const isOwner = ownerId === uid && actor.get("role") === "owner";
  const isAdmin = ownerId !== uid && actor.get("role") === "admin";
  if (organization.get("status") !== "active" ||
      actor.get("organizationId") !== id || actor.get("userId") !== uid ||
      actor.get("status") !== "active" || (!isOwner && !isAdmin)) {
    throw new HttpsError("permission-denied", "Member access required.");
  }
  return {uid, org, members, ownerId, isOwner, actor};
}

const ownershipDocument = "ownershipTransfers";

export async function listMembers(request: CallableRequest) {
  const after = request.data?.after == null ?
    null : validateId(request.data.after);
  return db.runTransaction(async (tx) => {
    const {org, members, isOwner, ownerId, uid} =
      await memberAccess(tx, request);
    const offer = (await tx.get(org.collection(ownershipDocument)
      .doc("current"))).data();
    const visibleOffer = offer?.state === "pending" &&
      offer.expiresAt instanceof Timestamp &&
      offer.expiresAt.toMillis() > Date.now() &&
      (offer.from === uid || offer.to === uid) ? {
        id: offer.id, direction: offer.from === uid ? "sent" : "received",
        otherMemberId: offer.from === uid ? offer.to : offer.from,
        expiresAt: offer.expiresAt.toMillis(),
      } : null;
    let query = members.orderBy(FieldPath.documentId());
    if (after) query = query.startAfter(after);
    const result = await tx.get(query.limit(26));
    const scanned = result.docs.slice(0, 25);
    const page = scanned.filter((member) =>
      member.get("organizationId") === member.ref.parent.parent?.id &&
      member.get("userId") === member.id &&
      ["owner", ...memberRoles].includes(member.get("role")) &&
      ["active", "suspended"].includes(member.get("status")));
    const profiles = page.length ? await tx.getAll(...page.map((member) =>
      db.collection("users").doc(member.id))) : [];
    return {
      next: result.size > 25 ? scanned[scanned.length - 1].id : null,
      ownershipOffer: visibleOffer,
      members: page.map((member, index) => {
        const status = member.get("status");
        const role = member.get("role");
        const name = profiles[index].get("displayName");
        return {id: member.id, status, role,
          name: typeof name === "string" && name.trim() ?
            name.trim().slice(0, 120) : member.id,
          revision: member.get("accessRevision") ?? 0,
          canManage: member.id !== uid && member.id !== ownerId &&
            memberRoles.includes(role) && (isOwner || role !== "admin") &&
            ["active", "suspended"].includes(status)};
      }),
    };
  }, {readOnly: true});
}

export async function offerOwnership(request: CallableRequest) {
  const data = requireObject(request.data);
  const targetId = validateId(data.memberId);
  const expectedRevision = requireInteger(data.revision, "member revision",
    0, Number.MAX_SAFE_INTEGER - 1);
  const id = randomUUID();
  return db.runTransaction(async (tx) => {
    const {uid, org, members, isOwner, actor} =
      await memberAccess(tx, request);
    if (!isOwner || uid === targetId) {
      throw new HttpsError("permission-denied", "Owner access required.");
    }
    const ref = org.collection(ownershipDocument).doc("current");
    const [current, target] = await tx.getAll(ref, members.doc(targetId));
    const fromRevision = requireInteger(actor.get("accessRevision") ?? 0,
      "owner revision", 0, Number.MAX_SAFE_INTEGER - 1);
    if (target.get("userId") !== targetId ||
        target.get("organizationId") !== org.id ||
        target.get("status") !== "active" || target.get("role") !== "admin" ||
        (target.get("accessRevision") ?? 0) !== expectedRevision) {
      throw new HttpsError("failed-precondition",
        "Choose an active admin and refresh their details.");
    }
    const now = Date.now();
    const existing = current.data();
    if (existing?.state === "pending" &&
        existing.expiresAt instanceof Timestamp &&
        existing.expiresAt.toMillis() > now) {
      if (existing.from === uid && existing.to === targetId &&
          existing.toRevision === expectedRevision &&
          existing.fromRevision === fromRevision) {
        return {success: true, id: existing.id};
      }
      throw new HttpsError("failed-precondition",
        "Resolve the pending ownership offer before sending another.");
    }
    tx.set(ref, {id, from: uid, to: targetId, fromRevision,
      toRevision: expectedRevision, state: "pending",
      createdAt: FieldValue.serverTimestamp(),
      expiresAt: Timestamp.fromMillis(now + 24 * 60 * 60 * 1000)});
    return {success: true, id};
  });
}

export async function resolveOwnership(request: CallableRequest) {
  const data = requireObject(request.data);
  const id = validateId(data.offerId);
  const decision = data.decision;
  if (decision !== "accept" && decision !== "decline" &&
      decision !== "cancel") {
    throw new HttpsError("invalid-argument", "Invalid ownership response.");
  }
  const state = decision === "accept" ? "accepted" :
    decision === "decline" ? "declined" : "cancelled";
  return db.runTransaction(async (tx) => {
    const {uid, org, members, ownerId} = await memberAccess(tx, request);
    const ref = org.collection(ownershipDocument).doc("current");
    const offer = (await tx.get(ref)).data();
    if (!offer || offer.id !== id ||
        uid !== (decision === "cancel" ? offer.from : offer.to)) {
      throw new HttpsError("permission-denied", "Ownership offer unavailable.");
    }
    if (offer.state === state && offer.resolvedBy === uid) {
      return {success: true};
    }
    if (offer.state !== "pending" || ownerId !== offer.from ||
        !(offer.expiresAt instanceof Timestamp) ||
        offer.expiresAt.toMillis() <= Date.now()) {
      throw new HttpsError("failed-precondition", "Ownership offer expired.");
    }
    const now = FieldValue.serverTimestamp();
    if (decision === "accept") {
      const [from, to] = await tx.getAll(
        members.doc(offer.from), members.doc(offer.to));
      if (from.get("userId") !== offer.from ||
          from.get("organizationId") !== org.id ||
          from.get("status") !== "active" || from.get("role") !== "owner" ||
          (from.get("accessRevision") ?? 0) !== offer.fromRevision ||
          to.get("userId") !== offer.to ||
          to.get("organizationId") !== org.id ||
          to.get("status") !== "active" || to.get("role") !== "admin" ||
          (to.get("accessRevision") ?? 0) !== offer.toRevision) {
        throw new HttpsError("failed-precondition",
          "Member access changed. Request a new offer.");
      }
      tx.update(org, {ownerId: offer.to, updatedAt: now});
      tx.update(from.ref, {role: "admin",
        accessRevision: offer.fromRevision + 1, updatedAt: now});
      tx.update(to.ref, {role: "owner",
        accessRevision: offer.toRevision + 1, updatedAt: now});
    }
    tx.update(ref, {state, resolvedBy: uid, resolvedAt: now});
    tx.create(org.collection("audit_logs").doc(
      digest(["ownershipTransfer", id])
    ), {organizationId: org.id, operation: "ownershipTransfer",
      from: offer.from, to: offer.to, state, createdBy: uid, createdAt: now});
    return {success: true};
  });
}

export async function updateMember(request: CallableRequest) {
  const data = requireObject(request.data);
  const targetId = validateId(data.memberId);
  const revision = requireInteger(data.revision, "member revision",
    0, Number.MAX_SAFE_INTEGER - 1);
  const {role, status} = data;
  if (typeof role !== "string" || !memberRoles.includes(role) ||
      typeof status !== "string" ||
      !["active", "suspended", "removed"].includes(status)) {
    throw new HttpsError("invalid-argument", "Invalid member role or status.");
  }
  return db.runTransaction(async (tx) => {
    const {uid, members, org, ownerId, isOwner} =
      await memberAccess(tx, request);
    const target = members.doc(targetId);
    const current = await tx.get(target);
    const priorRole = current.get("role");
    const priorStatus = current.get("status");
    if (targetId === uid || targetId === ownerId ||
        current.get("userId") !== targetId ||
        current.get("organizationId") !== org.id ||
        !memberRoles.includes(priorRole) ||
        (!isOwner && (priorRole === "admin" || role === "admin")) ||
        (priorStatus === "removed" && status !== "removed") ||
        (status === "removed" && role !== priorRole) ||
        !["active", "suspended", "removed"].includes(priorStatus)) {
      throw new HttpsError("permission-denied", "Member cannot be changed.");
    }
    if (priorRole === role && priorStatus === status) return {success: true};
    if ((current.get("accessRevision") ?? 0) !== revision) {
      throw new HttpsError("failed-precondition",
        "Membership changed. Refresh.");
    }
    const now = FieldValue.serverTimestamp();
    tx.update(target, {role, status, accessRevision: revision + 1,
      updatedAt: now, ...(status === "removed" ? {removedAt: now} : {})});
    if (status === "removed") {
      tx.delete(db.collection("users").doc(targetId)
        .collection("memberships").doc(org.id));
    }
    tx.create(org.collection("audit_logs").doc(
      digest(["updateMember", targetId, revision])
    ), {organizationId: org.id, operation: "updateMember", targetId,
      createdBy: uid, priorRole, priorStatus, role, status, createdAt: now});
    return {success: true};
  });
}
