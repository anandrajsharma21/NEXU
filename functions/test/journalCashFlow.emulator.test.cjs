const assert = require("node:assert/strict");
const {test} = require("node:test");
const {randomUUID} = require("node:crypto");

if (process.env.GCLOUD_PROJECT !== "demo-nexu" ||
    !process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Run against the demo Firestore emulator.");
}

const {deleteApp, getApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {journalPeriod, postJournal, reverseJournal} =
  require("../lib/finance/finance.journal");

test("manual cash flow preserves classifications, legacy entries and reversals", async () => {
  const organizationId = "cash-flow-" + randomUUID();
  const org = db.collection("organizations").doc(organizationId);
  const request = (data, uid = "owner") => ({
    auth: {uid, token: {email_verified: true}},
    data: {organizationId, ...data},
  });
  const lines = (amount, counterpart, incoming = true) => [
    {accountId: "cash", debitMinor: incoming ? amount : 0, creditMinor: incoming ? 0 : amount},
    {accountId: counterpart, debitMinor: incoming ? 0 : amount, creditMinor: incoming ? amount : 0},
  ];
  const day = new Date(Date.now() + 330 * 60000).toISOString().slice(0, 10);
  const input = (id, amount, counterpart, cashActivity, incoming) => ({
    id, memo: id, lines: lines(amount, counterpart, incoming), cashActivity,
  });
  try {
    await org.set({ownerId: "owner", status: "active"});
    await org.collection("members").doc("owner").set({
      organizationId, userId: "owner", role: "owner", status: "active",
    });
    const seed = input("owner-investment", 1200, "equity", "financing", true);
    const first = await postJournal(request(seed));
    assert.deepEqual(await postJournal(request(seed)), first);
    await assert.rejects(postJournal(request({...seed, cashActivity: "operating"})),
      {code: "already-exists"});
    await postJournal(request(input("receipt", 450, "revenue", "operating", true)));
    const payment = await postJournal(request(input("spend", 700, "inventory", "investing", false)));
    await reverseJournal(request({id: payment.id, reason: "Corrected"}));
    await org.collection("journals").doc("legacy").set({
      organizationId, postedAt: new Date(), lines: lines(125, "revenue"),
    });
    await assert.rejects(async () => postJournal(request({
      id: "non-cash", memo: "Invalid classification", cashActivity: "operating", lines: [
        {accountId: "receivable", debitMinor: 50, creditMinor: 0},
        {accountId: "revenue", debitMinor: 0, creditMinor: 50},
      ],
    })), {code: "invalid-argument"});
    const result = await journalPeriod(request({start: day, end: day}));
    assert.equal(result.count, 5);
    assert.deepEqual(result.cashFlowMinor,
      {operating: 450, investing: 0, financing: 1200, unclassified: 125});
    const cash = result.accounts.find((account) => account.id === "cash");
    assert.equal(cash.debitMinor - cash.creditMinor, 1775);
    await assert.rejects(journalPeriod(request({start: day, end: day}, "outsider")),
      {code: "permission-denied"});
  } finally {
    await db.recursiveDelete(org);
    await deleteApp(getApp());
  }
});
