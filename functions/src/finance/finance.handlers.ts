import {
  DocumentSnapshot, FieldValue, Timestamp, Transaction,
} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {calculateBalance} from "./finance.balance";
import {defaultAccountSetting} from "./finance.default";
import {digest, financeActor, runOperation} from "./finance.operations";
import {FinancePaths, validateId} from "./finance.paths";
import {CreateTransactionInput, FinanceOperationResult} from "./finance.types";
import {
  requireCurrency, requireInteger, requireObject, requireString,
  requireTransactionType, validateCreateAccount, validateCreateTransaction,
} from "./finance.validation";

const reversalPrefix = "reversal-";

function accountBalance(
  snapshot: DocumentSnapshot, organizationId: string, currency: string
): number {
  const account = snapshot.data();
  if (!account || account.organizationId !== organizationId ||
      account.currency !== currency || account.isArchived !== false ||
      !Number.isSafeInteger(account.currentBalanceMinor)) {
    throw new HttpsError("failed-precondition", "Account is unavailable.");
  }
  return account.currentBalanceMinor;
}

async function post(
  tx: Transaction, uid: string, input: CreateTransactionInput,
  originalId?: string
): Promise<string> {
  const {organizationId: org, transactionId: id} = input;
  const entry = db.doc(FinancePaths.transaction(org, id));
  const source = db.doc(FinancePaths.account(org, input.accountId));
  const destination = input.destinationAccountId === null ? null :
    db.doc(FinancePaths.account(org, input.destinationAccountId));
  const category = input.categoryId === null ? null :
    db.doc(FinancePaths.category(org, input.categoryId));

  const [entrySnap, sourceSnap, destinationSnap, categorySnap] =
    await Promise.all([
      tx.get(entry), tx.get(source),
      destination && tx.get(destination), category && tx.get(category),
    ]);
  if (entrySnap.exists) {
    throw new HttpsError("already-exists", "Transaction already recorded.");
  }
  if (categorySnap && (!categorySnap.exists ||
      categorySnap.get("organizationId") !== org ||
      categorySnap.get("isArchived") !== false ||
      categorySnap.get("type") !== input.type)) {
    throw new HttpsError("failed-precondition", "Category is unavailable.");
  }

  const balance = calculateBalance({
    type: input.type,
    amountMinor: input.amountMinor,
    sourceBalanceMinor: accountBalance(sourceSnap, org, input.currency),
    destinationBalanceMinor: destinationSnap ?
      accountBalance(destinationSnap, org, input.currency) : undefined,
    allowNegativeBalance: sourceSnap.get("type") === "creditCard",
  });
  const now = FieldValue.serverTimestamp();
  tx.update(source, {
    currentBalanceMinor: balance.sourceBalanceMinor,
    updatedAt: now,
  });
  if (destination) {
    tx.update(destination, {
      currentBalanceMinor: balance.destinationBalanceMinor,
      updatedAt: now,
    });
  }

  const {transactionId, ...fields} = input;
  tx.create(entry, {
    ...fields,
    transactionDate: Timestamp.fromMillis(input.transactionDate),
    status: "completed",
    sourceModule: originalId ? "financeReversal" : null,
    sourceId: originalId ?? null,
    createdBy: uid,
    createdAt: now,
    updatedAt: now,
  });
  return transactionId;
}

export function createAccount(
  request: CallableRequest
): Promise<FinanceOperationResult> {
  const uid = financeActor(request);
  const input = validateCreateAccount(request.data);
  const {accountId, ...fields} = input;
  const org = input.organizationId;
  return runOperation(uid, org, "createAccount", accountId, input,
    async (tx) => {
      const ref = db.doc(FinancePaths.account(org, accountId));
      if ((await tx.get(ref)).exists) {
        throw new HttpsError("already-exists", "Account already exists.");
      }
      const now = FieldValue.serverTimestamp();
      tx.create(ref, {
        ...fields,
        currentBalanceMinor: input.openingBalanceMinor,
        isDefault: false,
        isArchived: false,
        createdBy: uid,
        createdAt: now,
        updatedAt: now,
      });
      return accountId;
    });
}

export function renameAccount(
  request: CallableRequest
): Promise<FinanceOperationResult> {
  const uid = financeActor(request);
  const data = requireObject(request.data);
  const org = validateId(data.organizationId);
  const id = validateId(data.accountId);
  const requestId = validateId(data.requestId);
  const name = requireString(data.name, "account name", 80);
  const revision = requireInteger(data.nameRevision, "name revision",
    0, Number.MAX_SAFE_INTEGER - 1);
  return runOperation(uid, org, "renameAccount", requestId,
    {id, name, revision}, async (tx) => {
      const ref = db.doc(FinancePaths.account(org, id));
      const account = await tx.get(ref);
      if (account.get("organizationId") !== org ||
          account.get("isArchived") !== false) {
        throw new HttpsError("failed-precondition", "Account is unavailable.");
      }
      if ((account.get("nameRevision") ?? 0) !== revision) {
        throw new HttpsError("failed-precondition",
          "Account name changed. Reopen the editor to refresh it.");
      }
      if (account.get("name") !== name) {
        tx.update(ref, {name, nameRevision: revision + 1,
          updatedAt: FieldValue.serverTimestamp()});
      }
      return id;
    });
}

export function createTransaction(
  request: CallableRequest
): Promise<FinanceOperationResult> {
  const uid = financeActor(request);
  const input = validateCreateTransaction(request.data);
  const {organizationId: org, transactionId: id} = input;
  if (id.startsWith(reversalPrefix)) {
    throw new HttpsError("invalid-argument", "Reserved transaction ID.");
  }
  return runOperation(uid, org, "createTransaction", id, input, async (tx) => {
    if ((await tx.get(closedTransaction(org, uid, id))).exists) {
      throw new HttpsError("failed-precondition", "Posting attempt closed.");
    }
    return post(tx, uid, input);
  });
}

function closedTransaction(org: string, uid: string, id: string) {
  return db.doc(FinancePaths.organization(org))
    .collection("closedFinanceAttempts").doc(digest([uid, id]));
}

export async function resolveTransactionAttempt(request: CallableRequest) {
  const uid = financeActor(request);
  const org = validateId(request.data?.organizationId);
  const id = validateId(request.data?.transactionId);
  const closure = closedTransaction(org, uid, id);
  const receipt = db.collection(FinancePaths.auditLogs(org))
    .doc(digest(["createTransaction", id]));
  const entry = db.doc(FinancePaths.transaction(org, id));
  const result = await runOperation(uid, org, "resolveTransactionAttempt",
    closure.id, id, async (tx) => {
      const [posted, transaction] = await tx.getAll(receipt, entry);
      if (posted.exists || transaction.exists) {
        if ((posted.exists && posted.get("createdBy") !== uid) ||
            (transaction.exists && transaction.get("createdBy") !== uid)) {
          throw new HttpsError("permission-denied", "Posting unavailable.");
        }
        return "recorded";
      }
      tx.create(closure, {createdBy: uid, transactionId: id,
        createdAt: FieldValue.serverTimestamp()});
      return "closed";
    });
  return {status: result.id};
}

const systemCategories = [
  {id: "sales", name: "Sales", type: "income"},
  {id: "other-income", name: "Other income", type: "income"},
  {id: "rent", name: "Rent", type: "expense"},
  {id: "utilities", name: "Utilities", type: "expense"},
  {id: "supplies", name: "Supplies", type: "expense"},
  {id: "other-expense", name: "Other expense", type: "expense"},
];

export function initializeCategories(
  request: CallableRequest
): Promise<FinanceOperationResult> {
  const uid = financeActor(request);
  const org = validateId(requireObject(request.data).organizationId);
  return runOperation(uid, org, "initializeCategories", "v1", org,
    async (tx) => {
      const refs = systemCategories.map(({id}) =>
        db.doc(FinancePaths.category(org, id)));
      const snapshots = await tx.getAll(...refs);
      const now = FieldValue.serverTimestamp();
      snapshots.forEach((snapshot, index) => {
        if (!snapshot.exists) {
          const {name, type} = systemCategories[index];
          tx.create(refs[index], {
            organizationId: org, name, type, isSystem: true, isArchived: false,
            createdAt: now, updatedAt: now,
          });
        }
      });
      return org;
    }, false);
}

export function archiveAccount(
  request: CallableRequest
): Promise<FinanceOperationResult> {
  const uid = financeActor(request);
  const data = requireObject(request.data);
  const org = validateId(data.organizationId);
  const id = validateId(data.accountId);
  return runOperation(uid, org, "archiveAccount", id, id, async (tx) => {
    const ref = db.doc(FinancePaths.account(org, id));
    const account = await tx.get(ref);
    if (!account.exists || account.get("organizationId") !== org ||
        account.get("currentBalanceMinor") !== 0) {
      throw new HttpsError("failed-precondition", "A zero balance is needed.");
    }
    if (account.get("isDefault") === true) {
      const setting = await tx.get(defaultAccountSetting(org));
      if (setting.get("accountId") === id) {
        tx.delete(setting.ref);
      }
    }
    tx.update(ref, {
      isArchived: true,
      isDefault: false,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return id;
  });
}

export function reverseTransaction(
  request: CallableRequest
): Promise<FinanceOperationResult> {
  const uid = financeActor(request);
  const data = requireObject(request.data);
  const org = validateId(data.organizationId);
  const id = validateId(data.transactionId);
  const reason = requireString(data.reason, "reversal reason", 500);
  const reversalId = reversalPrefix + digest(id);
  const operation = "reverseTransaction";
  return runOperation(uid, org, operation, id, reason, async (tx) => {
    const original = await tx.get(db.doc(FinancePaths.transaction(org, id)));
    if (!original.exists || original.get("organizationId") !== org ||
        original.get("status") !== "completed" ||
        original.get("sourceModule") != null ||
        id.startsWith(reversalPrefix)) {
      throw new HttpsError("failed-precondition", "Entry cannot be reversed.");
    }
    const type = requireTransactionType(original.get("type"));
    const source = validateId(original.get("accountId"));
    const isTransfer = type === "transfer";
    const destination = isTransfer ?
      validateId(original.get("destinationAccountId")) : null;
    if (destination === source) {
      throw new HttpsError("failed-precondition", "Invalid transfer.");
    }
    return post(tx, uid, {
      organizationId: org,
      transactionId: reversalId,
      accountId: destination ?? source,
      destinationAccountId: isTransfer ? source : null,
      categoryId: null,
      type: isTransfer ? "transfer" : type === "income" ? "expense" : "income",
      amountMinor: requireInteger(original.get("amountMinor"), "amount", 1),
      currency: requireCurrency(original.get("currency")),
      title: "Reversal",
      description: reason,
      referenceNumber: null,
      transactionDate: Date.now(),
    }, id);
  }, false);
}
