const assert = require("node:assert/strict");
const {test} = require("node:test");
const {randomUUID} = require("node:crypto");
const project = "demo-nexu";
if (process.env.GCLOUD_PROJECT !== project ||
    !process.env.FIRESTORE_EMULATOR_HOST ||
    !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error("Run with the Auth, Firestore and Functions emulators.");
}
const {deleteApp, getApp} = require("firebase-admin/app");
const {auth, db} = require("../lib/core/firebase");
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST ?? "127.0.0.1:5001";
const endpoint = `http://${functionsHost}/${project}/us-central1`;
const authEndpoint = "http://" + process.env.FIREBASE_AUTH_EMULATOR_HOST +
  "/identitytoolkit.googleapis.com/v1/accounts";

async function post(url, body, token) {
  const response = await fetch(url, {
    method: "POST",
    headers: {"Content-Type": "application/json",
      ...(token ? {Authorization: "Bearer " + token} : {})},
    body: JSON.stringify(body),
  });
  return {status: response.status, body: await response.json()};
}

test("sales, draft invoices and paid purchase returns preserve workspace state", async () => {
  const organizationId = "sales-" + randomUUID();
  const email = organizationId + "@example.test";
  const password = "emulator-only-password";
  const org = db.collection("organizations").doc(organizationId);
  const {body: signup} = await post(authEndpoint + ":signUp?key=demo",
    {email, password, returnSecureToken: true});
  const uid = signup.localId;
  assert.ok(uid);
  try {
    await auth.updateUser(uid, {emailVerified: true});
    const {body: signin} = await post(authEndpoint + ":signInWithPassword?key=demo",
      {email, password, returnSecureToken: true});
    assert.ok(signin.idToken);
    await org.set({ownerId: uid, status: "active"});
    await org.collection("members").doc(uid).set({
      organizationId, userId: uid, role: "owner", status: "active",
    });
    const product = org.collection("products").doc("p1");
    await product.set({organizationId, name: "Test product", sku: "P1",
      purchasePriceMinor: 100, sellingPriceMinor: 200, stockQuantity: 10,
      lowStockThreshold: 1, isArchived: false, version: 1, schemaVersion: 1});
    const account = org.collection("financialAccounts").doc("cash");
    await account.set({organizationId, currency: "INR", type: "cash",
      isArchived: false, currentBalanceMinor: 0});
    await org.collection("customers").doc("c1").set({
      organizationId, isArchived: false, name: "Test customer",
    });
    const call = (name, data) => post(endpoint + "/" + name,
      {data: {organizationId, ...data}}, signin.idToken);
    const lines = [{productId: "p1", quantity: 2,
      discountMinor: 0, taxBasisPoints: 0}];
    const cash = {requestId: "cash1", lines, paymentMethod: "cash",
      accountId: "cash"};
    const first = await call("salesCheckout", cash);
    assert.equal(first.status, 200, JSON.stringify(first.body));
    assert.deepEqual(await call("salesCheckout", cash), first);
    const resolved = await call("salesResolveCheckout", {requestId: "cash1"});
    assert.deepEqual(resolved.body.result, {status: "recorded", id: first.body.result.id});
    const stale = {requestId: "never-posted"};
    const closed = await call("salesResolveCheckout", stale);
    assert.equal(closed.body.result.status, "closed");
    assert.deepEqual(await call("salesResolveCheckout", stale), closed);
    assert.equal((await call("salesCheckout", {...cash, ...stale})).body.error.status,
      "FAILED_PRECONDITION");
    assert.equal((await product.get()).get("stockQuantity"), 8);
    assert.equal((await account.get()).get("currentBalanceMinor"), 400);
    const credit = await call("salesCheckout", {requestId: "credit1",
      lines, paymentMethod: "credit", customerId: "c1"});
    assert.equal(credit.status, 200, JSON.stringify(credit.body));
    const saleId = credit.body.result.id;
    const payment = {saleId, accountId: "cash", requestId: "payment1",
      amountMinor: 150, reference: "test receipt"};
    const paid = await call("salesCollectReceivable", payment);
    assert.equal(paid.status, 200, JSON.stringify(paid.body));
    assert.deepEqual(await call("salesCollectReceivable", payment), paid);
    assert.equal((await account.get()).get("currentBalanceMinor"), 550);
    assert.equal((await org.collection("sales").doc(saleId).get())
      .get("receivableOutstandingMinor"), 250);
    assert.equal((await call("salesCollectReceivable", {...payment,
      requestId: "overpay", amountMinor: 251})).status, 400);
    assert.equal((await call("salesCancel", {saleId, reason: "Test"})).status, 400);
    assert.equal((await product.get()).get("stockQuantity"), 6);
    assert.equal((await org.collection("financialTransactions").get()).size, 2);

    const draft = await call("invoiceCreate", {saleId});
    assert.equal(draft.status, 200, JSON.stringify(draft.body));
    assert.deepEqual(await call("invoiceCreate", {saleId}), draft);
    const history = await call("invoiceList", {});
    assert.equal(history.status, 200, JSON.stringify(history.body));
    assert.equal(history.body.result.length, 1);
    assert.equal(history.body.result[0].id, saleId);
    assert.equal(history.body.result[0].totalMinor, 400);
    assert.equal(history.body.result[0].status, "draft");
    const edit = {invoiceId: saleId, revision: 0,
      reference: "  Customer order 4 ", paymentTerms: "Due in 14 days"};
    const edited = await call("invoiceEdit", edit);
    assert.equal(edited.status, 200, JSON.stringify(edited.body));
    assert.deepEqual(await call("invoiceEdit", edit), edited);
    assert.equal((await call("invoiceEdit",
      {...edit, reference: "Stale edit"})).status, 409);
    const updated = (await call("invoiceList", {})).body.result[0];
    assert.equal(updated.reference, "Customer order 4");
    assert.equal(updated.revision, 1);
    assert.equal(updated.totalMinor, 400);
    assert.equal((await call("invoiceList",
      {organizationId: "other-" + randomUUID()})).status, 403);
    const membership = org.collection("members").doc(uid);
    await membership.update({status: "suspended"});
    assert.equal((await call("invoiceList", {})).status, 403);
    await membership.update({status: "active"});
    const voided = await call("invoiceVoid",
      {invoiceId: saleId, reason: "Duplicate paperwork"});
    assert.equal(voided.status, 200, JSON.stringify(voided.body));
    assert.equal((await call("invoiceEdit", {...edit, revision: 1})).status, 400);
    assert.equal((await call("invoiceList", {})).body.result[0].status, "void");
    const cashId = first.body.result.id;
    assert.equal((await call("invoiceCreate", {saleId: cashId})).status, 200);
    const issuance = {invoiceId: cashId, revision: 0};
    assert.equal((await call("invoiceIssue", {...issuance, revision: 1})).status, 400);
    const issued = await call("invoiceIssue", issuance);
    assert.equal(issued.status, 200, JSON.stringify(issued.body));
    assert.match(issued.body.result.number, /^\d{4}\/00000001$/);
    assert.deepEqual(await call("invoiceIssue", issuance), issued);
    assert.equal((await call("invoiceVoid", {invoiceId: cashId, reason: "late"})).status, 400);
    assert.equal((await org.collection("sales").doc(saleId).get())
      .get("invoiceId"), undefined);

    await org.collection("suppliers").doc("supplier").set({
      organizationId, isArchived: false, name: "Test supplier",
    });
    const order = {requestId: "receive1", supplierId: "supplier",
      reference: "Bill A", accountId: "cash", lines: [
        {productId: "p1", quantity: 2, unitCostMinor: 100,
          discountMinor: 0, taxBasisPoints: 0},
      ]};
    const {accountId: _account, ...orderRequest} = order;
    const placed = await call("purchaseOrderCreate", orderRequest);
    assert.equal(placed.status, 200, JSON.stringify(placed.body));
    assert.deepEqual(await call("purchaseOrderCreate", orderRequest), placed);
    assert.deepEqual(await call("purchaseResolveOrder", {requestId: orderRequest.requestId}),
      {status: 200, body: {result: {status: "recorded"}}});
    const lateOrder = {...orderRequest, requestId: "interrupted-order"};
    const orderStatus = await call("purchaseResolveOrder", {requestId: lateOrder.requestId});
    assert.deepEqual(orderStatus, {status: 200, body: {result: {status: "closed"}}});
    assert.deepEqual(await call("purchaseResolveOrder", {requestId: lateOrder.requestId}), orderStatus);
    assert.equal((await call("purchaseOrderCreate", lateOrder)).status, 400);
    const orderRace = {...orderRequest, requestId: "racing-order"};
    const [creation, recovery] = await Promise.all([
      call("purchaseOrderCreate", orderRace),
      call("purchaseResolveOrder", {requestId: orderRace.requestId}),
    ]);
    assert.equal(recovery.status, 200);
    assert.equal(recovery.body.result.status, creation.status === 200 ? "recorded" : "closed");
    assert.ok([200, 400].includes(creation.status));
    assert.equal((await product.get()).get("stockQuantity"), 6);
    assert.equal((await account.get()).get("currentBalanceMinor"), 550);
    order.orderId = placed.body.result.id;
    const abandoned = await call("purchaseOrderCreate", {...orderRequest,
      requestId: "abandoned"});
    const cancelledId = abandoned.body.result.id;
    const cancel = await call("purchaseOrderCancel", {orderId: cancelledId});
    assert.equal(cancel.status, 200);
    assert.deepEqual(await call("purchaseOrderCancel", {orderId: cancelledId}), cancel);
    assert.equal((await call("purchaseReceive", {...order, orderId: cancelledId,
      requestId: "cancelled-receipt"})).status, 400);
    const closedReceipt = {...order, requestId: "interrupted-receipt"};
    const closedStatus = await call("purchaseResolveReceipt", {
      requestId: closedReceipt.requestId,
    });
    assert.equal(closedStatus.status, 200);
    assert.deepEqual(closedStatus.body.result, {status: "closed"});
    assert.equal((await call("purchaseReceive", closedReceipt)).status, 400);
    const receipt = await call("purchaseReceive", order);
    assert.equal(receipt.status, 200, JSON.stringify(receipt.body));
    assert.deepEqual(await call("purchaseReceive", order), receipt);
    const recordedStatus = await call("purchaseResolveReceipt", {
      requestId: order.requestId,
    });
    assert.deepEqual(recordedStatus.body.result, {status: "recorded"});
    assert.equal((await call("purchaseReceive", {...order,
      requestId: "duplicate-bill", reference: " bill a "})).status, 409);
    assert.equal((await product.get()).get("stockQuantity"), 8);
    assert.equal((await account.get()).get("currentBalanceMinor"), 350);
    const purchaseId = receipt.body.result.id;
    const returned = {purchaseId, productId: "p1", quantity: 1,
      requestId: "return1", reason: "Damaged goods"};
    const recordedReturn = await call("purchaseReturn", returned);
    assert.equal(recordedReturn.status, 200, JSON.stringify(recordedReturn.body));
    assert.deepEqual(await call("purchaseReturn", returned), recordedReturn);
    const refund = {purchaseId, accountId: "cash", requestId: "refund1",
      amountMinor: 100, reference: "Credit A"};
    const collected = await call("purchaseCollectRefund", refund);
    assert.equal(collected.status, 200, JSON.stringify(collected.body));
    assert.deepEqual(await call("purchaseCollectRefund", refund), collected);
    const purchase = await org.collection("purchases").doc(purchaseId).get();
    assert.equal(purchase.get("refundDueMinor"), 0);
    assert.equal(purchase.get("refundedMinor"), 100);
    assert.equal((await product.get()).get("stockQuantity"), 7);
    assert.equal((await account.get()).get("currentBalanceMinor"), 450);
    const period = new Date(Date.now() + 330 * 60000);
    const report = await call("financeMonthlyActivity", {
      year: period.getUTCFullYear(), month: period.getUTCMonth() + 1,
    });
    assert.equal(report.status, 200, JSON.stringify(report.body));
    assert.deepEqual(report.body.result, {income: 650, expense: 200, transfer: 0});
    const race = {requestId: "resolve-concurrently"};
    const [posted, resolution] = await Promise.all([
      call("salesCheckout", {...cash, ...race}), call("salesResolveCheckout", race),
    ]);
    assert.equal(resolution.status, 200);
    const recorded = resolution.body.result.status === "recorded";
    assert.equal(posted.status === 200, recorded);
    assert.equal((await product.get()).get("stockQuantity"), recorded ? 5 : 7);
    assert.equal((await account.get()).get("currentBalanceMinor"), recorded ? 850 : 450);
    const journal = await call("accountingPostJournal", {
      id: "opening-journal", memo: "Opening balances", lines: [
        {accountId: "cash", debitMinor: 500, creditMinor: 0},
        {accountId: "equity", debitMinor: 0, creditMinor: 500},
      ],
    });
    assert.equal(journal.status, 200, JSON.stringify(journal.body));
    const overview = await call("accountingOverview", {});
    assert.equal(overview.status, 200, JSON.stringify(overview.body));
    assert.equal(overview.body.result.journals[0].id, "opening-journal");
    const linkedReturn = {saleId: cashId, productId: "p1", requestId: "invoice-return",
      quantity: 1, reason: "Partial return"};
    const note = await call("salesReturn", linkedReturn);
    assert.equal(note.status, 200, JSON.stringify(note.body));
    assert.deepEqual(await call("salesReturn", linkedReturn), note);
    const doc = org.collection("invoices").doc(cashId);
    assert.equal((await doc.get()).get("creditedMinor"), 200);
    assert.equal((await doc.collection("creditNotes").doc(note.body.result.id).get())
      .get("number"), "CN/" + issued.body.result.number + "/1");
    assert.equal((await account.get()).get("currentBalanceMinor"), recorded ? 850 : 450);
  } finally {
    await db.recursiveDelete(org);
    await auth.deleteUser(uid);
    await deleteApp(getApp());
  }
});
