const assert = require("node:assert/strict");
const {after, test} = require("node:test");
if (!process.env.FIRESTORE_EMULATOR_HOST || process.env.GCLOUD_PROJECT !== "demo-nexu") {
  throw new Error("Run with the demo-nexu Firestore emulator.");
}
const {getApp, deleteApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {listInvoices} = require("../lib/invoices/invoice.list");
const {supplierBillKey} = require("../lib/purchases/purchase.bill");
const org = db.collection("organizations").doc("gst-input-credit-" + Date.now());
after(async () => {
  try {
    await db.recursiveDelete(org);
  } finally {
    await deleteApp(getApp());
  }
});

test("GSTR-2B review checks tenant, role, amounts and purchase returns", async () => {
  const gstin = "27AAPFU0939F1ZV";
  const supplierGstin = "27AAACR5055K1Z7";
  const batch = db.batch();
  batch.set(org, {ownerId: "owner", status: "active", gstin});
  for (const [uid, role] of [["owner", "owner"], ["staff", "employee"]]) {
    batch.set(org.collection("members").doc(uid), {
      userId: uid, organizationId: org.id, status: "active", role,
    });
  }
  batch.set(org.collection("suppliers").doc("supplier"), {organizationId: org.id,
    gstin: supplierGstin});
  for (const [number, fields] of [
    ["A1", {}], ["A2", {taxMinor: 2000}], ["A3", {returnedMinor: 300}],
    ["A4", {organizationId: "foreign"}],
  ]) {
    batch.set(org.collection("purchaseBillKeys").doc(supplierBillKey("supplier", number)),
      {supplierId: "supplier", purchaseId: number});
    batch.set(org.collection("purchases").doc(number), {
      organizationId: org.id, totalMinor: 11800, taxMinor: 1800,
      status: "received", supplierId: "supplier", ...fields,
    });
  }
  await batch.commit();
  const request = (uid, statementGstin = gstin) => ({
    auth: {uid, token: {email_verified: true}},
    data: {organizationId: org.id, gstInputCredit: {
      gstin: statementGstin, rows: ["a1", "A2", "A3", "A4", "A5"].map((number) =>
        ({supplierGstin, number, totalMinor: 11800, taxMinor: 1800})),
    }},
  });
  await assert.rejects(listInvoices(request("staff")), {code: "permission-denied"});
  await assert.rejects(listInvoices(request("owner", supplierGstin)),
    {code: "invalid-argument"});
  const matches = await listInvoices(request("owner"));
  assert.deepEqual(matches.map((match) => match.status), [
    "amounts-match", "amounts-differ", "return-review", "unmatched", "unmatched",
  ]);
  assert.equal(matches[2].returnedMinor, 300);
  assert.deepEqual(matches[3], {status: "unmatched"});
});
