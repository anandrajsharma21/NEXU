const assert = require("node:assert/strict");
const {test} = require("node:test");
const {randomUUID} = require("node:crypto");

if (process.env.GCLOUD_PROJECT !== "demo-nexu" ||
    !process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Run against the demo Firestore emulator.");
}

const {deleteApp, getApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {collectReceivable, resolveReceivableCollection} =
  require("../lib/sales/sales.receivable");

test("recovery and collection cannot both close and post the same customer payment", async () => {
  const organizationId = "collection-recovery-" + randomUUID();
  const org = db.collection("organizations").doc(organizationId);
  const account = org.collection("financialAccounts").doc("cash");
  const sale = org.collection("sales").doc("credit");
  const request = (data, uid = "owner") => ({
    auth: {uid, token: {email_verified: true}},
    data: {organizationId, ...data},
  });
  const collect = (requestId) => collectReceivable(request({
    requestId, saleId: sale.id, accountId: account.id,
    reference: "Demo collection", amountMinor: 100,
  }));
  const recover = (requestId, uid) =>
    resolveReceivableCollection(request({requestId}, uid));
  try {
    await org.set({ownerId: "owner", status: "active"});
    await Promise.all([
      ...["owner", "manager"].map((uid) => org.collection("members").doc(uid).set({
        organizationId, userId: uid, role: uid, status: "active",
      })),
      account.set({organizationId, currency: "INR", type: "cash",
        isArchived: false, currentBalanceMinor: 2000}),
      sale.set({organizationId, status: "completed", paymentMethod: "credit",
        totalMinor: 1000, receivableOutstandingMinor: 1000}),
    ]);
    await assert.rejects(recover("restricted", "manager"), {code: "permission-denied"});
    assert.deepEqual(await recover("late"), {status: "closed"});
    await assert.rejects(collect("late"), {code: "failed-precondition"});
    const recorded = await collect("posted");
    assert.deepEqual(await recover("posted"), {status: "recorded"});
    assert.deepEqual(await collect("posted"), recorded);
    const [posting, recovery] = await Promise.allSettled([
      collect("race"), recover("race"),
    ]);
    assert.equal(recovery.status, "fulfilled");
    const racedPosting = posting.status === "fulfilled";
    assert.deepEqual(recovery.value, {status: racedPosting ? "recorded" : "closed"});
    if (!racedPosting) assert.equal(posting.reason.code, "failed-precondition");
    assert.deepEqual(await recover("race"), recovery.value);
    assert.equal((await account.get()).get("currentBalanceMinor"), racedPosting ? 2200 : 2100);
    assert.equal((await sale.get()).get("receivableOutstandingMinor"), racedPosting ? 800 : 900);
  } finally {
    await db.recursiveDelete(org);
    await deleteApp(getApp());
  }
});
