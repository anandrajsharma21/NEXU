import {createHash, randomBytes} from "node:crypto";
import {
  DocumentData, FieldValue, Timestamp, Transaction,
} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";

const inviteRoles = ["admin", "manager", "employee"];

function invitationId(code: string): string {
  return createHash("sha256").update(code).digest("hex");
}

function actor(request: CallableRequest): {uid: string; email: string} {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in to continue.");
  }
  const email = request.auth.token.email;
  if (typeof email !== "string" || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verify your email first.");
  }
  return {uid: request.auth.uid, email: email.toLowerCase()};
}

function canInvite(
  orgId: string, owner: unknown, uid: string, role: string,
  member: DocumentData | undefined
): boolean {
  if (!member || member.status !== "active" ||
      member.userId !== uid || member.organizationId !== orgId) return false;
  return uid === owner ? member.role === "owner" :
    member.role === "admin" && role !== "admin";
}

async function takeQuota(
  tx: Transaction, orgId: string, uid: string
): Promise<() => void> {
  const ref = db.collection("organizations").doc(orgId)
    .collection("invitationLimits").doc(uid);
  const limit = await tx.get(ref);
  const day = Math.floor(Date.now() / 86400000);
  const count = limit.get("day") === day ? limit.get("count") : 0;
  if (!Number.isSafeInteger(count) || count >= 25) {
    throw new HttpsError("resource-exhausted", "Invitation limit reached.");
  }
  return () => tx.set(ref, {day, count: count + 1});
}

export async function createInvitation(request: CallableRequest) {
  const {uid, email: ownEmail} = actor(request);
  const {organizationId, email: rawEmail, role} = request.data ?? {};
  if (typeof organizationId !== "string" ||
      !/^[a-zA-Z0-9_-]{1,150}$/.test(organizationId) ||
      typeof rawEmail !== "string" || rawEmail.length > 254 ||
      typeof role !== "string" || !inviteRoles.includes(role)) {
    throw new HttpsError("invalid-argument", "Check the invitation details.");
  }
  const email = rawEmail.trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email === ownEmail) {
    throw new HttpsError("invalid-argument", "Enter a teammate's email.");
  }

  const code = randomBytes(24).toString("base64url");
  const invite = db.collection("invitations").doc(invitationId(code));
  const org = db.collection("organizations").doc(organizationId);
  const expiresAt = Timestamp.fromMillis(Date.now() + 7 * 86400000);
  await db.runTransaction(async (tx) => {
    const [orgSnap, inviter] = await tx.getAll(
      org, org.collection("members").doc(uid)
    );
    if (orgSnap.get("status") !== "active" ||
        !canInvite(organizationId, orgSnap.get("ownerId"), uid, role,
          inviter.data())) {
      throw new HttpsError("permission-denied", "Invitation access required.");
    }
    const recordQuota = await takeQuota(tx, organizationId, uid);
    recordQuota();
    tx.create(invite, {
      organizationId, email, role, inviterId: uid, expiresAt, status: "pending",
      createdAt: FieldValue.serverTimestamp(),
    });
  });
  return {code, expiresAt: expiresAt.toMillis()};
}

export async function respondToInvitation(request: CallableRequest) {
  const {uid, email} = actor(request);
  const {code, accept} = request.data ?? {};
  if (typeof code !== "string" || !/^[a-zA-Z0-9_-]{32}$/.test(code) ||
      typeof accept !== "boolean") {
    throw new HttpsError("invalid-argument", "Enter a valid invitation code.");
  }
  const invite = db.collection("invitations").doc(invitationId(code));
  return db.runTransaction(async (tx) => {
    const snapshot = await tx.get(invite);
    const data = snapshot.data();
    const unavailable = () => new HttpsError(
      "permission-denied", "Invitation is unavailable for this account."
    );
    if (!data || data.email !== email) throw unavailable();

    const {organizationId, inviterId, role, status, expiresAt} = data;
    const nextStatus = accept ? "accepted" : "rejected";
    if (status === nextStatus && data.resolvedBy === uid) {
      if (accept) {
        const member = await tx.get(db.collection("organizations")
          .doc(organizationId).collection("members").doc(uid));
        if (member.get("status") !== "active") throw unavailable();
      }
      return {organizationId, status};
    }
    if (status !== "pending" || !(expiresAt instanceof Timestamp) ||
        expiresAt.toMillis() <= Date.now() || !inviteRoles.includes(role)) {
      throw unavailable();
    }

    if (accept) {
      const org = db.collection("organizations").doc(organizationId);
      const member = org.collection("members").doc(uid);
      const [orgSnap, inviter, existing] = await tx.getAll(
        org, org.collection("members").doc(inviterId), member
      );
      if (orgSnap.get("status") !== "active" ||
          !canInvite(organizationId, orgSnap.get("ownerId"), inviterId, role,
            inviter.data())) {
        throw unavailable();
      }
      const removedAt = existing.get("removedAt");
      const invitedAt = data.createdAt;
      const revision = existing.get("accessRevision");
      if (existing.exists && (
        existing.get("status") !== "removed" ||
        existing.get("organizationId") !== organizationId ||
        existing.get("userId") !== uid || existing.get("role") === "owner" ||
        orgSnap.get("ownerId") === uid ||
        !(removedAt instanceof Timestamp) ||
        !(invitedAt instanceof Timestamp) ||
        invitedAt.toMillis() <= removedAt.toMillis() ||
        !Number.isSafeInteger(revision) || revision < 1 ||
        revision >= Number.MAX_SAFE_INTEGER
      )) {
        throw new HttpsError("already-exists", "A membership already exists.");
      }
      const now = FieldValue.serverTimestamp();
      const access = {
        organizationId, userId: uid, role, status: "active",
        invitedBy: inviterId, joinedAt: now, updatedAt: now,
        schemaVersion: 1,
      };
      if (existing.exists) {
        tx.update(member, {...access, accessRevision: revision + 1,
          removedAt: FieldValue.delete()});
      } else {
        tx.create(member, {...access, createdAt: now});
      }
      tx.set(db.collection("users").doc(uid)
        .collection("memberships").doc(organizationId), {
        organizationId, userId: uid, createdAt: now,
      });
    }

    tx.update(invite, {
      status: nextStatus, resolvedBy: uid,
      resolvedAt: FieldValue.serverTimestamp(),
    });
    return {organizationId, status: nextStatus};
  });
}
