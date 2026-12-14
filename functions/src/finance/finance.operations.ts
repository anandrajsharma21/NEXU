import {createHash} from "node:crypto";
import {FieldValue, Transaction} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";

import {db} from "../core/firebase";
import {FinancePaths, validateId} from "./finance.paths";
import {FinanceOperationResult} from "./finance.types";

export function digest(value: unknown): string {
  return createHash("sha256").update(JSON.stringify(value)).digest("hex");
}

export function financeActor(request: CallableRequest): string {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in to continue.");
  }
  if (request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verify your email first.");
  }
  return validateId(request.auth.uid);
}

export async function authorizeFinance(
  tx: Transaction, orgId: string, uid: string
): Promise<void> {
  const org = db.doc(FinancePaths.organization(orgId));
  const [orgSnap, memberSnap] = await tx.getAll(
    org, org.collection("members").doc(uid)
  );
  const member = memberSnap.data();
  const organization = orgSnap.data();

  if (!member || !organization || organization.status !== "active" ||
      member.userId !== uid || member.organizationId !== orgId ||
      member.status !== "active" ||
      !["owner", "admin"].includes(member.role) ||
      (member.role === "owner") !== (organization.ownerId === uid)) {
    throw new HttpsError("permission-denied", "Finance access is required.");
  }
}

// The receipt and the financial changes commit together. Replays must pass
// current authorization and match the actor and normalized original intent.
export async function runOperation(
  uid: string, orgId: string, operation: string, targetId: string,
  input: unknown, apply: (tx: Transaction) => Promise<string>,
  bindToActor = true
): Promise<FinanceOperationResult> {
  const receipt = db.collection(FinancePaths.auditLogs(orgId))
    .doc(digest([operation, targetId]));
  const fingerprint = digest([bindToActor ? uid : null, input]);
  const limit = db.doc(FinancePaths.organization(orgId))
    .collection("financeWriteLimits").doc(uid);
  const window = Math.floor(Date.now() / 60000);

  return db.runTransaction(async (tx) => {
    await authorizeFinance(tx, orgId, uid);
    const previous = await tx.get(receipt);
    if (previous.exists) {
      if (previous.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Operation already recorded.");
      }
      return {success: true, id: previous.get("resultId") as string};
    }
    const usage = await tx.get(limit);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count >= 60) {
      throw new HttpsError("resource-exhausted", "Wait before posting again.");
    }

    const resultId = await apply(tx);
    tx.set(limit, {window, count: count + 1});
    tx.create(receipt, {
      organizationId: orgId,
      operation,
      targetId,
      resultId,
      createdBy: uid,
      createdAt: FieldValue.serverTimestamp(),
      fingerprint,
    });
    return {success: true, id: resultId};
  });
}
