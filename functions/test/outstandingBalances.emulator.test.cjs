const assert = require("node:assert/strict");
const {test} = require("node:test");
const {randomUUID} = require("node:crypto");

if (process.env.GCLOUD_PROJECT !== "demo-nexu" ||
    !process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Run against the demo Firestore emulator.");
}

const {deleteApp, getApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {outstandingBalances} = require("../lib/finance/finance.report");

test("operational balances include legacy credits and exclude orders and cancelled sales", async () => {
  const organizationId = "outstanding-" + randomUUID();
  const org = db.collection("organizations").doc(organizationId);
  const other = db.collection("organizations").doc(organizationId + "-other");
  const request = (uid) => ({
    auth: {uid, token: {email_verified: true}},
    data: {organizationId},
  });
  try {
    const batch = db.batch();
    batch.set(org, {ownerId: "owner", status: "active"});
    for (const role of ["owner", "manager"]) {
      batch.set(org.collection("members").doc(role), {
        organizationId, role, userId: role, status: "active",
      });
    }
    for (const [id, data] of Object.entries({
      legacy: {status: "completed", paymentMethod: "credit", totalMinor: 600},
      partial: {status: "completed", paymentMethod: "credit",
        totalMinor: 400, receivablePaidMinor: 250},
      cancelled: {status: "cancelled", paymentMethod: "credit", totalMinor: 999},
      cash: {status: "completed", paymentMethod: "cash", totalMinor: 450},
    })) batch.set(org.collection("sales").doc(id), {organizationId, ...data});
    for (const [id, data] of Object.entries({
      legacy: {status: "received", totalMinor: 200},
      partial: {status: "received", totalMinor: 600, paidMinor: 100},
      returned: {status: "received", totalMinor: 500, paidMinor: 500,
        returnedMinor: 300, refundedMinor: 100, refundDueMinor: 200},
      ordered: {status: "ordered", totalMinor: 700},
    })) batch.set(org.collection("purchases").doc(id), {organizationId, ...data});
    batch.set(other.collection("sales").doc("foreign"), {organizationId: other.id,
      status: "completed", paymentMethod: "credit", totalMinor: 10000});
    batch.set(org.collection("journalBalances").doc("receivable"),
      {debitMinor: 1100, creditMinor: 200});
    batch.set(org.collection("journalBalances").doc("payable"),
      {debitMinor: 200, creditMinor: 100});
    batch.set(other.collection("journalBalances").doc("receivable"),
      {debitMinor: 20000, creditMinor: 0});
    await batch.commit();
    await assert.rejects(outstandingBalances(request("manager")), {code: "permission-denied"});
    await assert.rejects(outstandingBalances(request("outside")), {code: "permission-denied"});
    assert.deepEqual(await outstandingBalances(request("owner")), {
      receivablesMinor: 750,
      payablesMinor: 700,
      supplierRefundsDueMinor: 200,
    });
    const reconcile = request("owner");
    reconcile.data.includeLedgerReconciliation = true;
    assert.deepEqual(await outstandingBalances(reconcile), {
      receivablesMinor: 750,
      payablesMinor: 700,
      supplierRefundsDueMinor: 200,
      ledgerReceivablesMinor: 900,
      ledgerPayablesMinor: -100,
      receivablesDifferenceMinor: -150,
      payablesDifferenceMinor: 800,
    });
  } finally {
    await db.recursiveDelete(org);
    await db.recursiveDelete(other);
    await deleteApp(getApp());
  }
});
