const assert = require("node:assert/strict");
const {test} = require("node:test");
const {randomUUID} = require("node:crypto");

if (process.env.GCLOUD_PROJECT !== "demo-nexu" ||
    !process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Run against the demo Firestore emulator.");
}

const {deleteApp, getApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {monthlyActivity, setExpenseBudget} = require("../lib/finance/finance.report");

test("category budgets isolate expense categories, periods, permissions and revisions", async () => {
  const organizationId = "category-budget-" + randomUUID();
  const org = db.collection("organizations").doc(organizationId);
  const categories = org.collection("transactionCategories");
  const transactions = org.collection("financialTransactions");
  const month = {year: 2026, month: 1};
  const request = (data, uid = "owner") => ({
    auth: {uid, token: {email_verified: true}},
    data: {organizationId, ...month, ...data},
  });
  const budget = {...month, categoryId: "materials", revision: 0, amountMinor: 200};
  try {
    await org.set({ownerId: "owner", status: "active"});
    const batch = db.batch();
    for (const role of ["owner", "manager"]) {
      batch.set(org.collection("members").doc(role),
        {organizationId, userId: role, role, status: "active"});
    }
    for (const categoryId of ["materials", "travel", "sales"]) {
      batch.set(categories.doc(categoryId), {organizationId, name: categoryId,
        type: categoryId === "sales" ? "income" : "expense", isArchived: false});
    }
    for (const [id, categoryId, transactionDate, status, amountMinor] of [
      ["first", "materials", new Date("2025-12-31T18:30:00Z"), "completed", 150],
      ["other", "travel", new Date("2026-01-05T01:00:00Z"), "completed", 40],
      ["next-month", "materials", new Date("2026-01-31T18:30:00Z"), "completed", 70],
      ["pending", "materials", new Date("2026-01-05T01:00:00Z"), "pending", 99],
    ]) {
      batch.set(transactions.doc(id),
        {organizationId, categoryId, transactionDate, status, amountMinor,
          currency: "INR", type: "expense"});
    }
    await batch.commit();
    await assert.rejects(setExpenseBudget(request(budget, "manager")),
      {code: "permission-denied"});
    await assert.rejects(setExpenseBudget(request({...budget, categoryId: "sales"})),
      {code: "failed-precondition"});
    await assert.rejects(monthlyActivity(request({categoryId: "other-workspace"})),
      {code: "failed-precondition"});
    const saved = await setExpenseBudget(request(budget));
    assert.deepEqual(await setExpenseBudget(request(budget)), saved);
    await assert.rejects(setExpenseBudget(request({...budget, amountMinor: 900})),
      {code: "already-exists"});
    await setExpenseBudget(request({revision: 0, amountMinor: 300}));
    assert.deepEqual(await monthlyActivity(request({categoryId: "materials"})),
      {expense: 150, budgetMinor: 200, budgetRevision: 1});
    assert.deepEqual(await monthlyActivity(request({categoryId: "travel"})), {expense: 40});
    assert.deepEqual(await monthlyActivity(request({categoryId: "materials", month: 2})), {expense: 70});
    assert.deepEqual(await monthlyActivity(request({})),
      {expense: 190, income: 0, transfer: 0, budgetMinor: 300, budgetRevision: 1});
    await categories.doc("materials").update({isArchived: true});
    assert.deepEqual(await monthlyActivity(request({categoryId: "materials"})),
      {expense: 150, budgetMinor: 200, budgetRevision: 1});
    await assert.rejects(setExpenseBudget(request({...budget, revision: 1})),
      {code: "failed-precondition"});
  } finally {
    await db.recursiveDelete(org);
    await deleteApp(getApp());
  }
});
