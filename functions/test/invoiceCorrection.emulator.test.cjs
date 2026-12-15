const assert = require("node:assert/strict");
const {after, test} = require("node:test");
if (!process.env.FIRESTORE_EMULATOR_HOST || process.env.GCLOUD_PROJECT !== "demo-nexu") {
  throw new Error("Run with the demo-nexu Firestore emulator.");
}
const {getApp, deleteApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {editInvoice} = require("../lib/invoices/invoice.edit");
const {listInvoices} = require("../lib/invoices/invoice.list");
const {Timestamp} = require("firebase-admin/firestore");
const org = db.collection("organizations").doc("commercial-correction-" + Date.now());
after(async () => {
  try {
    await db.recursiveDelete(org);
  } finally {
    await deleteApp(getApp());
  }
});

test("issued invoice corrections append without changing the original invoice", async () => {
  const invoice = org.collection("invoices").doc("record");
  const original = {organizationId: org.id, status: "issued", saleId: "record",
    invoiceNumber: "T/2026/00000001", reference: "PO old",
    paymentTerms: "Due today", gst: {taxMinor: 1800}, createdAt: Timestamp.now()};
  const batch = db.batch();
  batch.set(org, {ownerId: "owner", status: "active"});
  batch.set(invoice, original);
  for (const [uid, role] of [["owner", "owner"], ["staff", "employee"]]) {
    batch.set(org.collection("members").doc(uid), {
      userId: uid, organizationId: org.id, status: "active", role,
    });
  }
  await batch.commit();
  const request = (changes = {}, uid = "owner") => ({
    auth: {uid, token: {email_verified: true}},
    data: {organizationId: org.id, invoiceId: invoice.id, revision: 0,
      reference: "PO new", paymentTerms: "Due in 10 days",
      correctionReason: "Corrected customer reference", ...changes},
  });
  await assert.rejects(editInvoice(request({}, "staff")), {code: "permission-denied"});
  await assert.rejects(editInvoice(request({taxMinor: 0})), {code: "invalid-argument"});
  const writes = await Promise.all([editInvoice(request()), editInvoice(request())]);
  assert.deepEqual(writes[0], writes[1]);
  await assert.rejects(editInvoice(request({reference: "Conflicting PO"})),
    {code: "aborted"});
  await editInvoice(request({revision: 1, paymentTerms: "Due in 14 days"}));
  const saved = (await invoice.get()).data();
  for (const [key, value] of Object.entries(original)) {
    assert.deepEqual(saved[key], value);
  }
  assert.equal(saved.commercialCorrection.revision, 2);
  assert.equal(saved.commercialCorrection.paymentTerms, "Due in 14 days");
  const [row] = await listInvoices(request());
  assert.equal(row.reference, "PO old");
  assert.equal(row.commercialCorrection.reference, "PO new");
  assert.ok(row.commercialCorrection.createdAt > 0);
  const history = await invoice.collection("commercialCorrections").orderBy("revision").get();
  assert.deepEqual(history.docs.map((doc) => doc.get("paymentTerms")),
    ["Due in 10 days", "Due in 14 days"]);
});
