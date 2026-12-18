import {
  AggregateField, FieldValue, Query, Timestamp,
} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {
  authorizeFinance, financeActor, runOperation,
} from "./finance.operations";
import {FinancePaths, validateId} from "./finance.paths";
import {requireInteger} from "./finance.validation";

function period(request: CallableRequest) {
  const year = requireInteger(request.data?.year, "year", 1900, 9999);
  const month = requireInteger(request.data?.month, "month", 1, 12);
  return {year, month, id: year + "-" + String(month).padStart(2, "0")};
}

function budgetRef(orgId: string, periodId: string, categoryId: string | null) {
  const month = db.doc(FinancePaths.organization(orgId))
    .collection("monthlyExpenseBudgets").doc(periodId);
  return categoryId ? month.collection("categoryBudgets").doc(categoryId) :
    month;
}

export async function outstandingBalances(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const reconcile = request.data?.includeLedgerReconciliation;
  if (reconcile !== undefined && typeof reconcile !== "boolean") {
    throw new HttpsError("invalid-argument", "Choose a valid balance report.");
  }
  const org = db.doc(FinancePaths.organization(orgId));
  const credit = org.collection("sales")
    .where("status", "==", "completed").where("paymentMethod", "==", "credit");
  const purchases = org.collection("purchases")
    .where("status", "==", "received");
  return db.runTransaction(async (tx) => {
    await authorizeFinance(tx, orgId, uid);
    const checked = (value: number | bigint) => {
      const number = Number(value);
      if (!Number.isSafeInteger(number) || number < 0) {
        throw new HttpsError("out-of-range", "Balance exceeds range.");
      }
      return number;
    };
    // Separate sums keep older documents with missing payment fields included.
    const sum = async (query: Query, field: string) => {
      const result = await tx.get(query.aggregate({
        total: AggregateField.sum(field),
      }));
      return BigInt(checked(result.data().total));
    };
    const [billed, collected, credits, cashRefunds, purchased, returned,
      paid, due, refunded] =
      await Promise.all([
        sum(credit, "totalMinor"),
        sum(credit, "receivablePaidMinor"),
        sum(credit, "receivableReturnedMinor"),
        sum(credit, "receivableRefundMinor"),
        sum(purchases, "totalMinor"),
        sum(purchases, "returnedMinor"),
        sum(purchases, "paidMinor"),
        sum(purchases, "refundDueMinor"),
        sum(purchases, "refundedMinor"),
      ]);
    // Purchased goods net of returns plus refunds due or collected minus paid.
    // This also reads older receipts whose outstanding amount was derived.
    const receivables = billed - collected - credits + cashRefunds;
    const payables = purchased - returned + due + refunded - paid;
    const balances = {
      receivablesMinor: checked(receivables),
      payablesMinor: checked(payables),
      supplierRefundsDueMinor: checked(due),
    };
    if (!reconcile) return balances;
    const ledger = org.collection("journalBalances");
    const [receivable, payable] = await tx.getAll(
      ledger.doc("receivable"), ledger.doc("payable"));
    const normalBalance = (entry: typeof receivable, debitNormal: boolean) => {
      const debit = BigInt(checked(entry.exists ? entry.get("debitMinor") : 0));
      const credit = BigInt(
        checked(entry.exists ? entry.get("creditMinor") : 0));
      return debitNormal ? debit - credit : credit - debit;
    };
    const ledgerReceivables = normalBalance(receivable, true);
    const ledgerPayables = normalBalance(payable, false);
    const signed = (value: bigint) => value < 0 ?
      -checked(-value) : checked(value);
    return {
      ...balances,
      ledgerReceivablesMinor: signed(ledgerReceivables),
      ledgerPayablesMinor: signed(ledgerPayables),
      receivablesDifferenceMinor: signed(receivables - ledgerReceivables),
      payablesDifferenceMinor: signed(payables - ledgerPayables),
    };
  }, {readOnly: true});
}

export async function setExpenseBudget(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const {id} = period(request);
  const amount = requireInteger(request.data.amountMinor, "amountMinor", 0);
  const revision = requireInteger(request.data.revision, "revision",
    0, Number.MAX_SAFE_INTEGER - 1);
  const categoryId = request.data.categoryId == null ? null :
    validateId(request.data.categoryId);
  const ref = budgetRef(orgId, id, categoryId);
  const target = categoryId ? id + "/" + categoryId + "/" + revision :
    id + "/" + revision;
  return runOperation(uid, orgId, "setExpenseBudget", target,
    {id, amount, revision, ...(categoryId ? {categoryId} : {})}, async (tx) => {
      if (categoryId) {
        const category = await tx.get(db.doc(
          FinancePaths.category(orgId, categoryId)));
        if (category.get("organizationId") !== orgId ||
            category.get("type") !== "expense" ||
            category.get("isArchived") === true) {
          throw new HttpsError("failed-precondition",
            "Choose an active expense category.");
        }
      }
      const current = await tx.get(ref);
      if ((current.exists ? current.get("revision") : 0) !== revision) {
        throw new HttpsError("failed-precondition", "Refresh the budget.");
      }
      tx.set(ref, {organizationId: orgId, currency: "INR", amountMinor: amount,
        ...(categoryId ? {categoryId} : {}),
        revision: revision + 1, updatedBy: uid,
        updatedAt: FieldValue.serverTimestamp()});
      return id;
    });
}

export async function monthlyActivity(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const {year, month, id} = period(request);
  const categoryId = request.data.categoryId == null ? null :
    validateId(request.data.categoryId);
  const midnightIST = (m: number) =>
    Timestamp.fromMillis(Date.UTC(year, m, 1) - 330 * 60000);
  const entries = db.doc(FinancePaths.organization(orgId))
    .collection("financialTransactions")
    .where("currency", "==", "INR").where("status", "==", "completed")
    .where("transactionDate", ">=", midnightIST(month - 1))
    .where("transactionDate", "<", midnightIST(month));
  return db.runTransaction(async (tx) => {
    await authorizeFinance(tx, orgId, uid);
    const totals: Record<string, number> = {};
    const budget = await tx.get(budgetRef(orgId, id, categoryId));
    if (budget.exists) {
      totals.budgetMinor = budget.get("amountMinor");
      totals.budgetRevision = budget.get("revision");
    }
    if (categoryId) {
      const category = await tx.get(db.doc(
        FinancePaths.category(orgId, categoryId)));
      if (category.get("organizationId") !== orgId ||
          category.get("type") !== "expense") {
        throw new HttpsError("failed-precondition", "Category unavailable.");
      }
    }
    const types = categoryId ? ["expense"] : ["income", "expense", "transfer"];
    for (const type of types) {
      const query = entries.where("type", "==", type);
      const scoped = categoryId ? query.where("categoryId", "==", categoryId) :
        query;
      const summary = await tx.get(scoped
        .aggregate({amount: AggregateField.sum("amountMinor")}));
      const amount = summary.data().amount;
      if (!Number.isSafeInteger(amount) || amount < 0) {
        throw new HttpsError("out-of-range", "Report total exceeds range.");
      }
      totals[type] = amount;
    }
    return totals;
  }, {readOnly: true});
}
