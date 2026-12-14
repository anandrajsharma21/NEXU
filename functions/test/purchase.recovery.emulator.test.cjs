const assert = require("node:assert/strict");
const {test} = require("node:test");
const {randomUUID} = require("node:crypto");

if (process.env.GCLOUD_PROJECT !== "demo-nexu" ||
    !process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Run against the demo Firestore emulator.");
}

const {deleteApp, getApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {paySupplier} = require("../lib/purchases/purchase.payment");
const {collectSupplierRefund} = require("../lib/purchases/purchase.refund");
const {resolvePurchaseSettlement} =
  require("../lib/purchases/purchase.settlementRecovery");

test("supplier settlements recover atomically and keep payment and refund IDs separate", async () => {
  const organizationId = "settlement-" + randomUUID();
  const org = db.collection("organizations").doc(organizationId);
  const account = org.collection("financialAccounts").doc("cash");
  const payable = org.collection("purchases").doc("payable");
  const refundable = org.collection("purchases").doc("refundable");
  const request = (data, uid = "owner") => ({
    auth: {uid, token: {email_verified: true}},
    data: {organizationId, ...data},
  });
  try {
    await org.set({ownerId: "owner", status: "active"});
    await Promise.all([
      ...["owner", "manager"].map((uid) => org.collection("members").doc(uid)
        .set({organizationId, userId: uid, role: uid, status: "active"})),
      account.set({organizationId, currency: "INR", type: "cash",
        isArchived: false, currentBalanceMinor: 2000}),
      payable.set({organizationId, status: "received", totalMinor: 1000,
        outstandingMinor: 1000, paidMinor: 0}),
      refundable.set({organizationId, status: "received", totalMinor: 1000,
        returnedMinor: 100, paidMinor: 1000, outstandingMinor: 0, refundDueMinor: 100}),
    ]);
    const recover = (kind, requestId, uid) =>
      resolvePurchaseSettlement(request({kind, requestId}, uid));
    const settlement = {accountId: "cash", reference: "Demo settlement", amountMinor: 100};
    const payment = (id) => paySupplier(request({
      ...settlement, requestId: id, purchaseId: payable.id,
    }));
    const refund = (id) => collectSupplierRefund(request({
      ...settlement, requestId: id, purchaseId: refundable.id,
    }));

    await assert.rejects(recover("payment", "restricted", "manager"), {code: "permission-denied"});
    await assert.rejects(recover("refund", "restricted", "outsider"), {code: "permission-denied"});
    assert.deepEqual(await recover("payment", "shared"), {status: "closed"});
    await assert.rejects(payment("shared"), {code: "failed-precondition"});
    const postedRefund = await refund("shared");
    assert.deepEqual(await recover("refund", "shared"), {status: "recorded"});
    assert.deepEqual(await refund("shared"), postedRefund);

    const [posting, recovery] = await Promise.allSettled([
      payment("racing"), recover("payment", "racing"),
    ]);
    assert.equal(recovery.status, "fulfilled");
    const recorded = posting.status === "fulfilled";
    assert.deepEqual(recovery.value, {status: recorded ? "recorded" : "closed"});
    assert.deepEqual(await recover("payment", "racing"), recovery.value);
    if (!recorded) assert.equal(posting.reason.code, "failed-precondition");
    assert.equal((await account.get()).get("currentBalanceMinor"), recorded ? 2000 : 2100);
    assert.equal((await payable.get()).get("outstandingMinor"), recorded ? 900 : 1000);
    assert.equal((await refundable.get()).get("refundDueMinor"), 0);
  } finally {
    await db.recursiveDelete(org);
    await deleteApp(getApp());
  }
});
