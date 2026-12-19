const assert = require("node:assert/strict");
const {after, test} = require("node:test");

if (!process.env.FIRESTORE_EMULATOR_HOST ||
    process.env.GCLOUD_PROJECT !== "demo-nexu") {
  throw new Error("Run with the demo-nexu Firestore emulator.");
}

const {getApp, deleteApp} = require("firebase-admin/app");
const {Timestamp} = require("firebase-admin/firestore");
const {db} = require("../lib/core/firebase");
const {listInvoices} = require("../lib/invoices/invoice.list");
const {resolveSaleReturn, returnSale} = require("../lib/sales/sales.return");
const {collectReceivable} = require("../lib/sales/sales.receivable");
const {confirmRefund} = require("../lib/sales/sales.refund");
const {postSalesFinance} = require("../lib/sales/sales.finance");
const {outstandingBalances} = require("../lib/finance/finance.report");
const {createInvoice} = require("../lib/invoices/invoice.create");
const {voidInvoice} = require("../lib/invoices/invoice.void");
const {issueInvoice} = require("../lib/invoices/invoice.issue");
const org = db.collection("organizations").doc("invoice-balances-" + Date.now());

after(async () => {
  try {
    await db.recursiveDelete(org);
  } finally {
    await deleteApp(getApp());
  }
});

test("issued invoices surface only verified linked credit-sale balances",
  async () => {
    const batch = db.batch();
    batch.set(org, {ownerId: "owner", status: "active"});
    batch.set(org.collection("members").doc("owner"), {
      organizationId: org.id, userId: "owner", status: "active", role: "owner",
    });
    const cases = {
      legacy: {},
      partial: {receivablePaidMinor: 250, receivableOutstandingMinor: 750},
      settled: {receivablePaidMinor: 1000, receivableOutstandingMinor: 0},
      invalid: {receivablePaidMinor: 500, receivableOutstandingMinor: 1000},
      foreign: {organizationId: "foreign"},
      unlinked: {invoiceId: "some-other-invoice"},
      cash: {paymentMethod: "cash"},
    };
    for (const [id, overrides] of Object.entries(cases)) {
      batch.set(org.collection("invoices").doc(id), {
        organizationId: org.id, saleId: id, status: "issued",
        createdAt: Timestamp.now(), totalMinor: 1000, taxMinor: 0, lines: [],
      });
      batch.set(org.collection("sales").doc(id), {
        organizationId: org.id, invoiceId: id, paymentMethod: "credit",
        status: "completed", totalMinor: 1000, ...overrides,
      });
    }
    await batch.commit();
    const rows = await listInvoices({
      auth: {uid: "owner", token: {email_verified: true}},
      data: {organizationId: org.id},
    });
    const byId = Object.fromEntries(rows.map((row) => [row.id, row.creditBalance]));
    assert.deepEqual(byId.legacy, {paidMinor: 0, dueMinor: 1000});
    assert.deepEqual(byId.partial, {paidMinor: 250, dueMinor: 750});
    assert.deepEqual(byId.settled, {paidMinor: 1000, dueMinor: 0});
    for (const id of ["invalid", "foreign", "unlinked", "cash"]) {
      assert.equal(byId[id], null);
    }
  });

test("credit returns reduce the balance and refund only the amount collected",
  async () => {
    const saleId = "credit-return";
    const productId = "return-item";
    const sale = org.collection("sales").doc(saleId);
    const invoice = org.collection("invoices").doc(saleId);
    const account = org.collection("financialAccounts").doc("cash");
    const batch = db.batch();
    const original = await outstandingBalances(request({}));
    const line = {productId, productName: "Item", quantity: 3, totalMinor: 300};
    batch.set(sale, {organizationId: org.id, invoiceId: saleId,
      paymentMethod: "credit", status: "completed", financeStatus: "partiallyPosted",
      totalMinor: 300, receivablePaidMinor: 100, receivableOutstandingMinor: 200,
      schemaVersion: 2, lines: [line]});
    batch.set(invoice, {organizationId: org.id, saleId, status: "issued",
      invoiceNumber: "2026/1", createdAt: Timestamp.now(), totalMinor: 300,
      taxMinor: 0, lines: [line]});
    batch.set(org.collection("products").doc(productId), {
      organizationId: org.id, name: "Item", stockQuantity: 1, version: 1,
      schemaVersion: 1, isArchived: false, purchasePriceMinor: 25,
      sellingPriceMinor: 100, sku: "RETURN", lowStockThreshold: 0,
    });
    batch.set(account, {organizationId: org.id, currency: "INR", type: "cash",
      isArchived: false, currentBalanceMinor: 100});
    await batch.commit();

    const ret = (requestId, quantity = 1) => request({
      requestId, saleId, productId, quantity, reason: "Returned item",
    });
    const first = await returnSale(ret("first"));
    assert.deepEqual(await returnSale(ret("first")), first);
    assert.deepEqual(await resolveSaleReturn(request({requestId: "first"})),
      {status: "recorded"});
    const firstReceipt = org.collection("saleReturns").doc(first.id);
    assert.equal((await firstReceipt.get()).get("refundStatus"), "notRequired");
    await assert.rejects(confirmRefund(request({
      returnId: first.id, paymentReference: "nothing paid",
    })), {code: "failed-precondition"});

    const payment = {saleId, accountId: "cash", requestId: "collection",
      amountMinor: 40, reference: "Payment"};
    await assert.rejects(collectReceivable(request({...payment, amountMinor: 101})),
      {code: "failed-precondition"});
    await collectReceivable(request(payment));
    const second = await returnSale(ret("second"));
    const receipt = (await org.collection("saleReturns").doc(second.id).get()).data();
    assert.equal(receipt.amountMinor, 100);
    assert.equal(receipt.receivableAppliedMinor, 60);
    assert.equal(receipt.refundMinor, 40);
    const row = (await listInvoices(request({}))).find((item) => item.id === saleId);
    assert.deepEqual(row.creditBalance, {paidMinor: 140, dueMinor: 0,
      returnedMinor: 200, refundMinor: 40});
    await confirmRefund(request({returnId: second.id, paymentReference: "Bank-40"}));
    const posting = request({kind: "refund", sourceId: second.id, accountId: "cash"});
    assert.deepEqual(await postSalesFinance(posting), await postSalesFinance(posting));
    assert.equal((await account.get()).get("currentBalanceMinor"), 100);
    const [postingResult, recovery] = await Promise.allSettled([
      returnSale(ret("third")),
      resolveSaleReturn(request({requestId: "third"})),
    ]);
    assert.equal(recovery.status, "fulfilled");
    assert.equal(recovery.value.status,
      postingResult.status === "fulfilled" ? "recorded" : "closed");
    if (postingResult.status === "rejected") {
      assert.equal(postingResult.reason.code, "failed-precondition");
      await assert.rejects(returnSale(ret("third")), {code: "failed-precondition"});
      await returnSale(ret("replacement"));
    }
    assert.deepEqual(await resolveSaleReturn(request({requestId: "third"})),
      recovery.value);
    await assert.rejects(returnSale(ret("excess")), {code: "invalid-argument"});
    assert.equal((await sale.get()).get("receivableRefundMinor"), 140);
    assert.equal((await invoice.get()).get("creditedMinor"), 300);
    assert.equal((await org.collection("products").doc(productId).get())
      .get("stockQuantity"), 4);
    assert.deepEqual(await outstandingBalances(request({})), original);
  });

function request(data) {
  return {auth: {uid: "owner", token: {email_verified: true}},
    data: {organizationId: org.id, ...data}};
}

test("void draft replacement keeps history and links only the active invoice",
  async () => {
    const saleId = "replacement-sale";
    const orgId = org.id;
    const sale = org.collection("sales").doc(saleId);
    await sale.set({organizationId: orgId, status: "completed", schemaVersion: 2,
      paymentMethod: "credit", financeStatus: "unposted", lines: [],
      grossMinor: 1000, taxableMinor: 1000, taxMinor: 0, totalMinor: 1000});
    const first = await createInvoice(request({saleId}));
    await voidInvoice(request({invoiceId: first.id, reason: "Wrong reference"}));
    const replacements = await Promise.all([
      createInvoice(request({saleId})), createInvoice(request({saleId})),
    ]);
    assert.deepEqual(replacements[0], replacements[1]);
    const id = replacements[0].id;
    assert.notEqual(id, first.id);
    await assert.rejects(issueInvoice(request({invoiceId: first.id, revision: 0})),
      {code: "failed-precondition"});
    await voidInvoice(request({invoiceId: first.id, reason: "Retry"}));
    assert.equal((await sale.get()).get("invoiceId"), id);
    await issueInvoice(request({invoiceId: id, revision: 0}));
    const rows = await listInvoices(request({}));
    const original = rows.find((row) => row.id === first.id);
    const replacement = rows.find((row) => row.id === id);
    assert.equal(original.voidReason, "Wrong reference");
    assert.equal(replacement.replacesDraftNumber, original.draftNumber);
    assert.equal(replacement.saleId, saleId);
    assert.deepEqual(replacement.creditBalance, {paidMinor: 0, dueMinor: 1000});
  });
