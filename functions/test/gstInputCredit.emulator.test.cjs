const assert = require("node:assert/strict");
const {after, test} = require("node:test");
if (!process.env.FIRESTORE_EMULATOR_HOST || process.env.GCLOUD_PROJECT !== "demo-nexu") {
  throw new Error("Run with the demo-nexu Firestore emulator.");
}
const {getApp, deleteApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {listInvoices} = require("../lib/invoices/invoice.list");
const {supplierBillKey} = require("../lib/purchases/purchase.bill");
const {receivePurchase} = require("../lib/purchases/purchase.receive");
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
    ["A1", {billDate: "2026-12-13"}],
    ["A2", {taxMinor: 2000, billDate: "2026-12-12"}],
    ["A3", {returnedMinor: 300}],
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
        ({supplierGstin, number, totalMinor: 11800, taxMinor: 1800,
          billDate: "2026-12-13"})),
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
  assert.deepEqual(matches.slice(0, 3).map((match) => match.billDateMatch),
    ["match", "mismatch", "unverified"]);
  assert.equal(matches[1].ledgerBillDate, "2026-12-12");
  const invalidDate = request("owner");
  invalidDate.data.gstInputCredit.rows[0].billDate = "2026-02-30";
  await assert.rejects(listInvoices(invalidDate), {code: "invalid-argument"});
  assert.deepEqual(matches[3], {status: "unmatched"});
});

test("a dated taxable receipt can be retried and matched in GSTR-2B", async () => {
  await org.set({ownerId: "owner", status: "active", gstin: "27AAPFU0939F1ZV"});
  await org.collection("members").doc("owner").set({
    userId: "owner", organizationId: org.id, status: "active", role: "owner",
  });
  await org.collection("suppliers").doc("supplier").set({
    organizationId: org.id, gstin: "27AAACR5055K1Z7", isArchived: false,
  });
  const product = org.collection("products").doc("gst-item");
  await product.set({
    organizationId: org.id, name: "Demo item", sku: "GST-1",
    sellingPriceMinor: 12000, purchasePriceMinor: 10000,
    stockQuantity: 0, lowStockThreshold: 0, isArchived: false,
    version: 1, schemaVersion: 1,
  });
  const auth = {uid: "owner", token: {email_verified: true}};
  const request = {
    auth,
    data: {
      organizationId: org.id, supplierId: "supplier", requestId: "dated",
      reference: "DATED-1", billDate: "2026-12-13",
      lines: [{
        productId: product.id, quantity: 1, unitCostMinor: 10000,
        discountMinor: 0, taxBasisPoints: 1800,
      }],
    },
  };
  const receive = (billDate) => receivePurchase({
    ...request, data: {...request.data, billDate},
  });
  await assert.rejects(receive("2026-02-29"), {code: "invalid-argument"});
  const receipt = await receivePurchase(request);
  assert.deepEqual(await receivePurchase(request), receipt);
  await assert.rejects(receive("2026-12-14"), {code: "already-exists"});
  assert.equal((await product.get()).get("stockQuantity"), 1);
  const [match] = await listInvoices({
    auth,
    data: {organizationId: org.id, gstInputCredit: {
      gstin: "27AAPFU0939F1ZV",
      rows: [{
        supplierGstin: "27AAACR5055K1Z7", number: request.data.reference,
        billDate: request.data.billDate, totalMinor: 11800, taxMinor: 1800,
      }],
    }},
  });
  assert.equal(match.status, "amounts-match");
  assert.equal(match.billDateMatch, "match");
});
