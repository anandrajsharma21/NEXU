import {FieldValue, Timestamp, Transaction} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {
  authorizeFinance, digest, financeActor, runOperation,
} from "./finance.operations";
import {FinancePaths, validateId} from "./finance.paths";
import {requireInteger, requireString} from "./finance.validation";

const chart = [
  {id: "cash", name: "Cash and bank", type: "Asset"},
  {id: "receivable", name: "Receivables", type: "Asset"},
  {id: "inventory", name: "Inventory", type: "Asset"},
  {id: "payable", name: "Payables", type: "Liability"},
  {id: "tax", name: "Tax payable", type: "Liability"},
  {id: "equity", name: "Owner equity", type: "Equity"},
  {id: "revenue", name: "Revenue", type: "Revenue"},
  {id: "expense", name: "Operating expense", type: "Expense"},
  {id: "cost", name: "Cost of sales", type: "Expense"},
] as const;
type JournalLine = {accountId: string; debitMinor: number; creditMinor: number};
type CashActivity = "operating" | "investing" | "financing";

function cashActivity(value: unknown): CashActivity | null {
  if (value == null) return null;
  if (value === "operating" || value === "investing" || value === "financing") {
    return value;
  }
  throw new HttpsError("invalid-argument",
    "Choose a cash flow classification.");
}

function cashMovement(lines: JournalLine[]): number {
  return lines.reduce((total, line) => line.accountId === "cash" ?
    total + line.debitMinor - line.creditMinor : total, 0);
}

function requireLines(value: unknown): JournalLine[] {
  if (!Array.isArray(value) || value.length < 2 || value.length > 20) {
    throw new HttpsError("invalid-argument", "Enter 2 to 20 journal lines.");
  }
  let debit = 0;
  let credit = 0;
  const lines = value.map((line) => {
    const accountId = line?.accountId;
    if (!chart.some((account) => account.id === accountId)) {
      throw new HttpsError("invalid-argument", "Unknown ledger account.");
    }
    const debitMinor = requireInteger(line.debitMinor, "debit", 0);
    const creditMinor = requireInteger(line.creditMinor, "credit", 0);
    if ((debitMinor > 0) === (creditMinor > 0)) {
      throw new HttpsError("invalid-argument", "Choose one side per line.");
    }
    debit += debitMinor;
    credit += creditMinor;
    return {accountId, debitMinor, creditMinor};
  });
  if (!Number.isSafeInteger(debit) || debit !== credit ||
      new Set(lines.map((line) => line.accountId)).size < 2) {
    throw new HttpsError("invalid-argument", "Journal entries must balance.");
  }
  return lines;
}

async function post(
  tx: Transaction, orgId: string, uid: string, id: string, memo: string,
  lines: JournalLine[], reversalOf: string | null, activity: CashActivity | null
) {
  const org = db.doc(FinancePaths.organization(orgId));
  const entry = org.collection("journals").doc(id);
  const accounts = [...new Set(lines.map((line) => line.accountId))];
  const refs = accounts.map((account) =>
    org.collection("journalBalances").doc(account));
  const [prior, ...balances] = await tx.getAll(entry, ...refs);
  if (prior.exists) {
    throw new HttpsError("already-exists", "Journal entry already exists.");
  }
  const now = FieldValue.serverTimestamp();
  balances.forEach((balance, index) => {
    const accountId = accounts[index];
    let debitMinor = balance.exists ? balance.get("debitMinor") : 0;
    let creditMinor = balance.exists ? balance.get("creditMinor") : 0;
    for (const line of lines) {
      if (line.accountId !== accountId) continue;
      debitMinor += line.debitMinor;
      creditMinor += line.creditMinor;
    }
    if (!Number.isSafeInteger(debitMinor) ||
        !Number.isSafeInteger(creditMinor)) {
      throw new HttpsError("out-of-range", "Ledger balance exceeds range.");
    }
    tx.set(balance.ref, {debitMinor, creditMinor, updatedAt: now},
      {merge: true});
  });
  tx.create(entry, {organizationId: orgId, memo, lines, currency: "INR",
    ...(activity ? {cashActivity: activity} : {}),
    reversalOf, reversedByEntry: null, createdBy: uid, postedAt: now});
  return id;
}

function closedJournal(orgId: string, uid: string, id: string) {
  return db.doc(FinancePaths.organization(orgId))
    .collection("closedJournalAttempts").doc(digest([uid, id]));
}

function journalPostingId(value: unknown) {
  const id = validateId(value);
  if (id.startsWith("reverse-")) {
    throw new HttpsError("invalid-argument", "Reserved journal ID.");
  }
  return id;
}

export function postJournal(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const id = journalPostingId(request.data?.id);
  const memo = requireString(request.data?.memo, "memo", 300);
  const lines = requireLines(request.data?.lines);
  const activity = cashActivity(request.data?.cashActivity);
  if (activity && cashMovement(lines) === 0) {
    throw new HttpsError("invalid-argument",
      "Cash flow classification requires a net cash movement.");
  }
  const intent = {memo, lines, ...(activity ? {cashActivity: activity} : {})};
  return runOperation(uid, orgId, "postJournal", id, intent, async (tx) => {
    if ((await tx.get(closedJournal(orgId, uid, id))).exists) {
      throw new HttpsError("failed-precondition", "Journal attempt closed.");
    }
    return post(tx, orgId, uid, id, memo, lines, null, activity);
  });
}

export async function resolveJournal(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const id = journalPostingId(request.data?.id);
  const closure = closedJournal(orgId, uid, id);
  const entry = db.doc(FinancePaths.organization(orgId))
    .collection("journals").doc(id);
  const result = await runOperation(
    uid, orgId, "resolveJournal", closure.id, id,
    async (tx) => {
      const journal = await tx.get(entry);
      if (journal.exists) {
        if (journal.get("createdBy") !== uid) {
          throw new HttpsError("permission-denied", "Journal unavailable.");
        }
        return "recorded";
      }
      tx.create(closure, {createdBy: uid, journalId: id,
        createdAt: FieldValue.serverTimestamp()});
      return "closed";
    }
  );
  return {status: result.id};
}

export function reverseJournal(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const id = validateId(request.data?.id);
  const reason = requireString(request.data?.reason, "reason", 300);
  const target = db.doc(FinancePaths.organization(orgId))
    .collection("journals").doc(id);
  const reversalId = "reverse-" + digest(id);
  return runOperation(uid, orgId, "reverseJournal", id, reason, async (tx) => {
    const original = await tx.get(target);
    if (!original.exists || original.get("organizationId") !== orgId ||
        original.get("reversalOf") || original.get("reversedByEntry")) {
      throw new HttpsError("failed-precondition",
        "Journal cannot be reversed.");
    }
    const lines = requireLines(original.get("lines")).map((line) => ({
      accountId: line.accountId, debitMinor: line.creditMinor,
      creditMinor: line.debitMinor,
    }));
    await post(tx, orgId, uid, reversalId, reason, lines, id,
      cashActivity(original.get("cashActivity")));
    tx.update(target, {reversedByEntry: reversalId});
    return reversalId;
  });
}

export function renameJournalAccount(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const requestId = validateId(request.data?.requestId);
  const accountId = validateId(request.data?.accountId);
  const account = chart.find(({id}) => id === accountId);
  if (!account) {
    throw new HttpsError("invalid-argument", "Unknown ledger account.");
  }
  const name = requireString(request.data?.name, "account name", 80);
  const previousName = requireString(request.data?.previousName,
    "previous account name", 80);
  const balance = db.doc(FinancePaths.organization(orgId))
    .collection("journalBalances").doc(accountId);
  return runOperation(uid, orgId, "renameJournalAccount", requestId,
    {accountId, name, previousName}, async (tx) => {
      const current = await tx.get(balance);
      if ((current.get("name") ?? account.name) !== previousName) {
        throw new HttpsError("failed-precondition",
          "Account name changed. Refresh Accounting and try again.");
      }
      tx.set(balance, {
        name,
        ...(current.exists ? {} : {debitMinor: 0, creditMinor: 0}),
        updatedAt: FieldValue.serverTimestamp(),
      }, {merge: true});
      return accountId;
    });
}

export async function journalOverview(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const org = db.doc(FinancePaths.organization(orgId));
  return db.runTransaction(async (tx) => {
    await authorizeFinance(tx, orgId, uid);
    const balances = await tx.getAll(...chart.map(({id}) =>
      org.collection("journalBalances").doc(id)));
    const journals = await tx.get(org.collection("journals")
      .orderBy("postedAt", "desc").limit(50));
    return {
      accounts: chart.map((account, index) => ({
        ...account, name: balances[index].get("name") ?? account.name,
        debitMinor: balances[index].get("debitMinor") ?? 0,
        creditMinor: balances[index].get("creditMinor") ?? 0,
      })),
      journals: journals.docs.map((doc) => {
        const entry = doc.data();
        return {id: doc.id, memo: entry.memo, lines: entry.lines,
          cashActivity: entry.cashActivity ?? null,
          reversalOf: entry.reversalOf, reversedByEntry: entry.reversedByEntry,
          postedAt: (entry.postedAt as Timestamp).toMillis()};
      }),
    };
  }, {readOnly: true});
}

function indiaMidnight(value: unknown) {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value) ||
      value < "1900-01-01" || value > "9998-12-31") {
    throw new HttpsError("invalid-argument", "Enter a calendar date.");
  }
  const timestamp = Date.parse(value);
  if (!Number.isFinite(timestamp) ||
      new Date(timestamp).toISOString().slice(0, 10) !== value) {
    throw new HttpsError("invalid-argument", "Enter a valid calendar date.");
  }
  return timestamp - 330 * 60000;
}

export async function journalPeriod(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const start = indiaMidnight(request.data?.start);
  const end = indiaMidnight(request.data?.end) + 86400000;
  if (end <= start || end - start > 366 * 86400000) {
    throw new HttpsError("invalid-argument", "Choose up to 366 days.");
  }
  const org = db.doc(FinancePaths.organization(orgId));
  const query = org.collection("journals")
    .where("postedAt", ">=", Timestamp.fromMillis(start))
    .where("postedAt", "<", Timestamp.fromMillis(end))
    .orderBy("postedAt").limit(200);
  return db.runTransaction(async (tx) => {
    await authorizeFinance(tx, orgId, uid);
    const balances = await tx.getAll(...chart.map(({id}) =>
      org.collection("journalBalances").doc(id)));
    const accounts = chart.map((account, index) => ({
      ...account, name: balances[index].get("name") ?? account.name,
      debitMinor: 0, creditMinor: 0,
    }));
    const cashFlowMinor = {operating: 0, investing: 0, financing: 0,
      unclassified: 0};
    let count = 0;
    let batch = await tx.get(query);
    while (batch.size) {
      for (const entry of batch.docs) {
        const lines = requireLines(entry.get("lines"));
        const activity = cashActivity(entry.get("cashActivity")) ??
          "unclassified";
        cashFlowMinor[activity] += cashMovement(lines);
        for (const line of lines) {
          const balance = accounts.find((a) => a.id === line.accountId)!;
          balance.debitMinor += line.debitMinor;
          balance.creditMinor += line.creditMinor;
          if (!Number.isSafeInteger(balance.debitMinor) ||
              !Number.isSafeInteger(balance.creditMinor)) {
            throw new HttpsError("out-of-range", "Period total exceeds range.");
          }
        }
      }
      count += batch.size;
      if (batch.size < 200) break;
      batch = await tx.get(query.startAfter(batch.docs[batch.size - 1]));
    }
    return {accounts, count, cashFlowMinor};
  }, {readOnly: true});
}
