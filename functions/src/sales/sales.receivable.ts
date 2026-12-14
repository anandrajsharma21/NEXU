import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {FinancePaths, validateId} from "../finance/finance.paths";
import {calculateBalance} from "../finance/finance.balance";
import {financeActor, runOperation} from "../finance/finance.operations";
import {inventoryKey} from "../inventory/inventory.validation";

function collectionId(uid: string, requestId: string) {
  return "collection-" + inventoryKey([uid, requestId]);
}

function collectionClosure(orgId: string, id: string) {
  return db.doc(FinancePaths.organization(orgId))
    .collection("closedSalesCollections").doc(id);
}

export async function resolveReceivableCollection(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const id = collectionId(uid, validateId(request.data?.requestId));
  const entry = db.doc(FinancePaths.transaction(orgId, id));
  const result = await runOperation(
    uid, orgId, "resolveReceivableCollection", id, id, async (tx) => {
      const saved = await tx.get(entry);
      if (saved.exists) {
        if (saved.get("organizationId") !== orgId ||
            saved.get("createdBy") !== uid ||
            saved.get("sourceModule") !== "salesCollection") {
          throw new HttpsError("permission-denied", "Collection unavailable.");
        }
        return "recorded";
      }
      tx.create(collectionClosure(orgId, id), {
        createdBy: uid, createdAt: FieldValue.serverTimestamp(),
      });
      return "closed";
    }
  );
  return {status: result.id};
}

export async function collectReceivable(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "saleId", "accountId",
        "requestId", "amountMinor", "reference"].includes(k)) ||
      !Number.isSafeInteger(d.amountMinor) || d.amountMinor <= 0 ||
      typeof d.reference !== "string" || !d.reference.trim() ||
      d.reference.trim().length > 200) {
    throw new HttpsError("invalid-argument", "Invalid collection.");
  }
  const orgId = validateId(d.organizationId);
  const saleId = validateId(d.saleId);
  const accountId = validateId(d.accountId);
  const id = collectionId(uid, validateId(d.requestId));
  const fingerprint = inventoryKey([saleId, accountId, d.amountMinor,
    d.reference.trim()]);
  const org = db.collection("organizations").doc(orgId);
  const sale = org.collection("sales").doc(saleId);
  const account = db.doc(FinancePaths.account(orgId, accountId));
  const entry = db.doc(FinancePaths.transaction(orgId, id));
  return db.runTransaction(async (tx) => {
    const [o, m, s, a, e, closed] = await tx.getAll(org,
      org.collection("members").doc(uid), sale, account, entry,
      collectionClosure(orgId, id));
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Collection denied.");
    }
    if (e.exists) {
      if (e.get("sourceModule") !== "salesCollection" ||
          e.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id};
    }
    if (closed.exists) {
      throw new HttpsError("failed-precondition", "Collection attempt closed.");
    }
    if (!s.exists || s.get("organizationId") !== orgId ||
        s.get("status") !== "completed" ||
        s.get("paymentMethod") !== "credit") {
      throw new HttpsError("failed-precondition", "Credit sale unavailable.");
    }
    const original = s.get("totalMinor");
    const paid = s.get("receivablePaidMinor") ?? 0;
    const outstanding = s.get("receivableOutstandingMinor") ?? original;
    if (![original, paid, outstanding].every(Number.isSafeInteger) ||
        paid < 0 || outstanding < 0 || paid + outstanding !== original ||
        d.amountMinor > outstanding) {
      throw new HttpsError("failed-precondition",
        "Invalid outstanding amount.");
    }
    if (!a.exists || a.get("organizationId") !== orgId ||
        a.get("currency") !== "INR" || a.get("isArchived") !== false ||
        !["cash", "bank", "upi", "wallet"].includes(a.get("type"))) {
      throw new HttpsError("failed-precondition", "Account unavailable.");
    }
    const balance = calculateBalance({type: "income",
      amountMinor: d.amountMinor,
      sourceBalanceMinor: a.get("currentBalanceMinor")});
    const remaining = outstanding - d.amountMinor;
    const now = FieldValue.serverTimestamp();
    tx.update(account, {currentBalanceMinor: balance.sourceBalanceMinor,
      updatedAt: now});
    tx.create(entry, {organizationId: orgId, accountId,
      destinationAccountId: null, categoryId: null, type: "income",
      amountMinor: d.amountMinor, currency: "INR", title: "Credit collection",
      description: null, referenceNumber: d.reference.trim(),
      transactionDate: now, status: "completed",
      sourceModule: "salesCollection",
      sourceId: saleId, fingerprint, createdBy: uid,
      createdAt: now, updatedAt: now});
    tx.update(sale, {receivableOriginalMinor: original,
      receivablePaidMinor: paid + d.amountMinor,
      receivableOutstandingMinor: remaining,
      receivableStatus: remaining === 0 ? "settled" : "partial",
      financeStatus: remaining === 0 ? "posted" : "partiallyPosted",
      updatedAt: now});
    return {success: true, id};
  });
}
