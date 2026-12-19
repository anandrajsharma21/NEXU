const assert = require("node:assert/strict");
const {before, after, test} = require("node:test");

if (!process.env.FIRESTORE_EMULATOR_HOST ||
    process.env.GCLOUD_PROJECT !== "demo-nexu") {
  throw new Error("Run the suite against the demo-nexu Firestore emulator.");
}

const {getApp, deleteApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const finance = require("../lib/finance/finance.handlers");
const {addFinanceCategory, archiveFinanceCategory, restoreFinanceCategory} =
  require("../lib/finance/finance.categories");
const {setDefaultAccount, defaultAccountSetting} = require("../lib/finance/finance.default");
const {monthlyActivity, setExpenseBudget} = require("../lib/finance/finance.report");
const {journalOverview, journalPeriod, postJournal, resolveJournal, reverseJournal} = require("../lib/finance/finance.journal");
const {issueInvoice} = require("../lib/invoices/invoice.issue");
const {listInvoices} = require("../lib/invoices/invoice.list");
const {buildGstInvoice, gstInvoiceDetails} = require("../lib/invoices/invoice.gst");
const {returnSale} = require("../lib/sales/sales.return");
const {readSubscription} = require("../lib/workspace/workspace.subscription");
const {teamRoster, teamUpdate} = require("../lib/team/team.handlers");

const org = db.collection("organizations").doc("finance-" + Date.now());
const request = (data, uid = "finance-owner", verified = true) => ({
  auth: {uid, token: {email_verified: verified}},
  data: {organizationId: org.id, ...data},
});
const account = (id, openingBalanceMinor = 0, extras = {}) =>
  request({accountId: id, name: id, type: "cash", currency: "INR",
    openingBalanceMinor, ...extras});
const transaction = (id, extras = {}) =>
  request({transactionId: id, accountId: "source", currency: "INR",
    title: id, transactionDate: Date.now(), amountMinor: 100,
    type: "expense", ...extras});
const accountRef = (id) => org.collection("financialAccounts").doc(id);
const entry = (id) => org.collection("financialTransactions").doc(id);

before(async () => {
  await org.set({ownerId: "finance-owner", status: "active"});
  await Promise.all([
    ["finance-owner", "owner", "active"],
    ["finance-admin", "admin", "active"],
    ["finance-manager", "manager", "active"],
    ["finance-employee", "employee", "active"],
    ["finance-inactive", "admin", "suspended"],
  ].map(([userId, role, status]) => org.collection("members").doc(userId).set({
    organizationId: org.id, userId, role, status,
  })));
});
after(async () => {
  try {
    await db.recursiveDelete(org);
  } finally {
    await deleteApp(getApp());
  }
});

test("team records isolate payroll, reject stale writes and preserve historical attendance", async () => {
  const day = "2026-12-11";
  const update = (fields, uid) => teamUpdate(request({day, code: "e-1", ...fields}, uid));
  const roster = (uid) => teamRoster(request({day}, uid));
  const profile = {action: "profile", revision: 0, name: "Taylor", title: "Clerk", active: true};
  const attendance = {action: "attendance", revision: 0, status: "present"};
  const payroll = {action: "payroll", grossMinor: 10000, deductionsMinor: 1500};
  await update(profile);
  await update(profile);
  await assert.rejects(update({...profile, title: "Director"}), {code: "aborted"});
  await update(attendance, "finance-manager");
  await assert.rejects(update({...attendance, status: "leave"}), {code: "aborted"});
  await assert.rejects(update({...attendance, day: "2026-02-30"}), {code: "invalid-argument"});
  await assert.rejects(update(payroll, "finance-manager"), {code: "permission-denied"});
  await assert.rejects(update({...payroll, deductionsMinor: 11000}), {code: "invalid-argument"});
  await update(payroll);
  await update({...payroll, day: "2026-12-01"});
  await assert.rejects(update({...payroll, grossMinor: 20000}), {code: "already-exists"});
  const owner = (await roster()).employees[0];
  assert.equal(owner.code, "E-1");
  assert.equal(owner.payroll.netMinor, 8500);
  assert.equal(owner.attendanceRevision, 1);
  const manager = (await roster("finance-manager")).employees[0];
  assert.equal(manager.attendance, "present");
  assert.equal(Object.hasOwn(manager, "payroll"), false);
  await assert.rejects(roster("finance-employee"), {code: "permission-denied"});
  await assert.rejects(teamRoster(request({day, organizationId: "other-team"})), {code: "permission-denied"});
  await update({...profile, active: false, revision: 1});
  await assert.rejects(update(attendance), {code: "failed-precondition"});
  assert.equal((await roster()).employees[0].attendance, "present");
});

test("account requests derive balance and actor and reject conflicting replays", async () => {
  const input = account("source", 150, {currentBalanceMinor: 9000, createdBy: "other"});
  const first = await finance.createAccount(input);
  assert.deepEqual(await finance.createAccount(input), first);
  await assert.rejects(async () => finance.createAccount(account("source", 10)),
    {code: "already-exists"});
  const fresh = (await accountRef("source").get()).data();
  assert.equal(fresh.currentBalanceMinor, 150);
  assert.equal(fresh.createdBy, "finance-owner");
});

test("account name changes preserve ledger fields and reject conflicting edits", async () => {
  await finance.createAccount(account("rename-target", 175));
  const rename = {accountId: "rename-target", requestId: "rename-first",
    name: "Counter cash", nameRevision: 0, currentBalanceMinor: 0};
  await assert.rejects(finance.renameAccount(request(rename, "finance-manager")),
    {code: "permission-denied"});
  await assert.rejects(finance.renameAccount(request({...rename, organizationId: "other-org"})),
    {code: "permission-denied"});
  const first = await finance.renameAccount(request(rename));
  assert.deepEqual(await finance.renameAccount(request(rename)), first);
  await assert.rejects(finance.renameAccount(request({...rename, name: "Different"})),
    {code: "already-exists"});
  await assert.rejects(finance.renameAccount(request({...rename, requestId: "stale"})),
    {code: "failed-precondition"});
  const renamed = (await accountRef("rename-target").get()).data();
  assert.equal(renamed.name, "Counter cash");
  assert.equal(renamed.nameRevision, 1);
  assert.equal(renamed.currentBalanceMinor, 175);
  assert.equal(renamed.openingBalanceMinor, 175);
  assert.equal(renamed.currency, "INR");
  assert.equal(renamed.type, "cash");
  await accountRef("rename-target").update({isArchived: true});
  await assert.rejects(finance.renameAccount(request({...rename, requestId: "archived", nameRevision: 1})),
    {code: "failed-precondition"});
});

test("owned posting recovery confirms records or seals an unposted attempt", async () => {
  await finance.createAccount(account("recovery-account", 125));
  const input = (transactionId) => transaction(transactionId, {
    accountId: "recovery-account", amountMinor: 25,
  });
  const recover = (transactionId, uid) => finance.resolveTransactionAttempt(
    request({transactionId}, uid));
  await assert.rejects(recover("not-posted", "finance-employee"),
    {code: "permission-denied"});
  assert.deepEqual(await recover("not-posted"), {status: "closed"});
  assert.deepEqual(await recover("not-posted"), {status: "closed"});
  await assert.rejects(finance.createTransaction(input("not-posted")),
    {code: "failed-precondition"});
  assert.equal((await entry("not-posted").get()).exists, false);
  await finance.createTransaction(input("was-posted"));
  assert.deepEqual(await recover("was-posted"), {status: "recorded"});
  await assert.rejects(recover("was-posted", "finance-admin"),
    {code: "permission-denied"});
  assert.equal((await accountRef("recovery-account").get()).get("currentBalanceMinor"), 100);
});

test("a workspace has one active default account and archiving it clears the preference", async () => {
  const select = (id, requestId, uid) => setDefaultAccount(
    request({accountId: id, requestId}, uid));
  await finance.createAccount(account("default-a"));
  await finance.createAccount(account("default-b"));
  await accountRef("default-a").update({isDefault: true});
  await assert.rejects(select("default-b", "select-b", "finance-employee"),
    {code: "permission-denied"});
  const first = await select("default-b", "select-b");
  assert.equal((await accountRef("default-a").get()).get("isDefault"), false);
  assert.equal((await accountRef("default-b").get()).get("isDefault"), true);
  await select("default-a", "select-a");
  assert.deepEqual(await select("default-b", "select-b"), first);
  assert.equal((await defaultAccountSetting(org.id).get()).get("accountId"), "default-a");
  assert.equal((await accountRef("default-b").get()).get("isDefault"), false);
  await finance.archiveAccount(request({accountId: "default-a"}));
  assert.equal((await defaultAccountSetting(org.id).get()).exists, false);
  assert.equal((await accountRef("default-a").get()).get("isDefault"), false);
  await assert.rejects(select("default-a", "archived-default"),
    {code: "failed-precondition"});
});

test("tenant and role checks run before writes", async () => {
  for (const [uid, verified] of [
    ["finance-employee", true], ["outsider", true], ["finance-inactive", true],
    ["finance-owner", false],
  ]) {
    await assert.rejects(async () => finance.createAccount(
      request(account("forbidden").data, uid, verified)), {code: "permission-denied"});
  }
  await assert.rejects(async () => finance.createAccount(
    request({...account("forbidden").data, organizationId: "another-business"})),
    {code: "permission-denied"});
  assert.equal((await accountRef("forbidden").get()).exists, false);
});

test("concurrent debits serialize and a reversal preserves the original", async () => {
  const debit = transaction("debit-a");
  const second = transaction("debit-b");
  const results = await Promise.allSettled([
    finance.createTransaction(debit), finance.createTransaction(second),
  ]);
  const successful = results.findIndex((result) => result.status === "fulfilled");
  assert.equal(results.filter((result) => result.status === "fulfilled").length, 1);
  assert.equal(results.find((result) => result.status === "rejected").reason.code,
    "failed-precondition");
  const original = successful === 0 ? debit : second;
  await finance.createTransaction(original);
  assert.equal((await accountRef("source").get()).get("currentBalanceMinor"), 50);
  const transactionId = original.data.transactionId;
  const reversal = request({transactionId, reason: "Incorrect entry"});
  const result = await finance.reverseTransaction(reversal);
  assert.deepEqual(await finance.reverseTransaction(reversal), result);
  assert.equal((await entry(result.id).get()).get("sourceId"), transactionId);
  assert.equal((await entry(transactionId).get()).get("status"), "completed");
  assert.equal((await accountRef("source").get()).get("currentBalanceMinor"), 150);
});

test("transfers move both balances and archive requires zero", async () => {
  await finance.createAccount(account("destination"));
  await finance.createTransaction(transaction("transfer", {
    destinationAccountId: "destination", type: "transfer", amountMinor: 150,
  }));
  assert.equal((await accountRef("source").get()).get("currentBalanceMinor"), 0);
  assert.equal((await accountRef("destination").get()).get("currentBalanceMinor"), 150);
  await assert.rejects(async () => finance.archiveAccount(
    request({accountId: "destination"})), {code: "failed-precondition"});
  await finance.archiveAccount(request({accountId: "source"}));
  assert.equal((await accountRef("source").get()).get("isArchived"), true);
});

test("system category seeding is repeatable for authorized admins", async () => {
  const first = await finance.initializeCategories(request({}));
  assert.deepEqual(await finance.initializeCategories(request({}, "finance-admin")), first);
  const categories = await org.collection("transactionCategories").get();
  assert.equal(categories.size, 6);
});

test("custom categories prevent duplicates and archive without changing transactions", async () => {
  const category = {name: "Freight and handling", type: "expense",
    requestId: "create-custom"};
  await assert.rejects(addFinanceCategory(request(category, "finance-employee")),
    {code: "permission-denied"});
  const created = await addFinanceCategory(request(category));
  assert.deepEqual(await addFinanceCategory(request(category)), created);
  await assert.rejects(addFinanceCategory(request({...category,
    name: "  FREIGHT  AND HANDLING", requestId: "duplicate-custom"})),
    {code: "already-exists"});
  await assert.rejects(archiveFinanceCategory(request({
    categoryId: "sales", requestId: "archive-system",
  })), {code: "failed-precondition"});
  await finance.createAccount(account("freight-cash", 300));
  const input = {accountId: "freight-cash", categoryId: created.id};
  await finance.createTransaction(transaction("freight-history", input));
  const archive = {categoryId: created.id, requestId: "archive-custom"};
  await archiveFinanceCategory(request(archive));
  await assert.rejects(finance.createTransaction(transaction("archived-category", input)),
    {code: "failed-precondition"});
  assert.equal((await entry("freight-history").get()).get("categoryId"), created.id);
  const restored = await restoreFinanceCategory(request({...archive,
    requestId: "restore-custom"}));
  assert.equal(restored.id, created.id);
  await archiveFinanceCategory(request(archive));
  await finance.createTransaction(transaction("restored-category", input));
  assert.equal((await accountRef("freight-cash").get()).get("currentBalanceMinor"), 100);
});

test("workspace subscription reads trusted grants and expires them", async () => {
  const subscription = db.collection("subscriptions").doc(org.id);
  try {
    assert.deepEqual(await readSubscription(request({})),
      {plan: "Basic", status: "active", features: []});
    const data = {organizationId: org.id, schemaVersion: 1, plan: "Test plan",
      status: "trial", validUntil: new Date(Date.now() + 60000), features: ["export"]};
    await subscription.set(data);
    assert.deepEqual((await readSubscription(request({}))).features, ["export"]);
    await subscription.update({validUntil: new Date(0)});
    assert.deepEqual(await readSubscription(request({})),
      {plan: "Test plan", status: "expired", features: []});
    await assert.rejects(readSubscription(request({}, "finance-employee")),
      {code: "permission-denied"});
  } finally {
    await subscription.delete();
  }
});

test("monthly budgets isolate periods, reject stale edits and replay safely", async () => {
  const period = {year: 2025, month: 7};
  const input = {...period, amountMinor: 15000, revision: 0};
  const first = await setExpenseBudget(request(input));
  assert.deepEqual(await setExpenseBudget(request(input)), first);
  assert.equal((await monthlyActivity(request(period))).budgetMinor, 15000);
  await assert.rejects(setExpenseBudget(request({...input, amountMinor: 5})),
    {code: "already-exists"});
  await assert.rejects(setExpenseBudget(request({...input, revision: 1}, "finance-employee")),
    {code: "permission-denied"});
  await assert.rejects(setExpenseBudget(request({...input, amountMinor: -1})),
    {code: "invalid-argument"});
  await setExpenseBudget(request({...input, revision: 1, amountMinor: 0}));
  const updated = await monthlyActivity(request(period));
  assert.equal(updated.budgetRevision, 2);
  assert.equal(updated.budgetMinor, 0);
  assert.equal((await monthlyActivity(request({...period, month: 8}))).budgetMinor, undefined);
});

test("journals post, replay and reverse with equal debits and credits", async () => {
  const id = "journal-1";
  const lines = [
    {accountId: "inventory", debitMinor: 200, creditMinor: 0},
    {accountId: "cash", debitMinor: 0, creditMinor: 100},
    {accountId: "payable", debitMinor: 0, creditMinor: 100},
  ];
  const entry = {id, memo: "Opening purchase", lines};
  await assert.rejects(async () =>
    postJournal(request({...entry, lines: lines.slice(0, 2)})),
    {code: "invalid-argument"});
  await assert.rejects(postJournal(request(entry, "finance-employee")),
    {code: "permission-denied"});
  const first = await postJournal(request(entry));
  assert.deepEqual(await postJournal(request(entry)), first);
  await assert.rejects(postJournal(request({...entry, memo: "Different"})),
    {code: "already-exists"});
  const before = await journalOverview(request({}));
  assert.equal(before.accounts.find((a) => a.id === "inventory").debitMinor, 200);
  assert.equal(before.journals.length, 1);
  const input = request({id, reason: "Correction"});
  const reversal = await reverseJournal(input);
  assert.deepEqual(await reverseJournal(input), reversal);
  const after = await journalOverview(request({}));
  assert.equal(after.journals.length, 2);
  for (const account of after.accounts) assert.equal(account.debitMinor, account.creditMinor);
  const original = after.journals.find((journal) => journal.id === id);
  assert.deepEqual(original.lines, lines);
  assert.equal(original.reversedByEntry, reversal.id);
  await assert.rejects(journalOverview(request({}, "finance-employee")),
    {code: "permission-denied"});
});

test("date-range journal covers all pages and uses inclusive Indian calendar dates", async () => {
  const input = {start: "2020-02-29", end: "2020-02-29"};
  const journals = org.collection("journals");
  const batch = db.batch();
  const lines = [
    {accountId: "cash", debitMinor: 23, creditMinor: 0},
    {accountId: "revenue", debitMinor: 0, creditMinor: 23},
  ];
  const start = Date.parse("2020-02-28T18:30:00Z");
  for (let i = 0; i < 201; i++) {
    batch.set(journals.doc("period-" + i), {lines, postedAt: new Date(start)});
  }
  batch.set(journals.doc("previous"), {lines, postedAt: new Date(start - 1)});
  batch.set(journals.doc("last"), {lines, postedAt: new Date(start + 86399999)});
  batch.set(journals.doc("next"), {lines, postedAt: new Date(start + 86400000)});
  await batch.commit();
  const report = await journalPeriod(request(input));
  assert.equal(report.count, 202);
  assert.equal(report.accounts.find((a) => a.id === "cash").debitMinor, 202 * 23);
  assert.equal(report.accounts.find((a) => a.id === "revenue").creditMinor, 202 * 23);
  await assert.rejects(journalPeriod(request(input, "finance-employee")), {code: "permission-denied"});
  await assert.rejects(journalPeriod(request({...input, end: "2020-02-30"})), {code: "invalid-argument"});
  await assert.rejects(journalPeriod(request({...input, start: "2018-01-01"})), {code: "invalid-argument"});
});

test("issued paid invoice returns credit stock and invoice exactly once", async () => {
  const sale = org.collection("sales").doc("issued-sale");
  const invoice = org.collection("invoices").doc(sale.id);
  const product = org.collection("products").doc("issued-product");
  await product.set({organizationId: org.id, name: "Sample", sku: "sample",
    schemaVersion: 1, version: 1, isArchived: false, stockQuantity: 1,
    purchasePriceMinor: 10, sellingPriceMinor: 101, lowStockThreshold: 0});
  await sale.set({organizationId: org.id, invoiceId: invoice.id, status: "completed",
    paymentMethod: "cash", financeStatus: "posted", schemaVersion: 2,
    lines: [{productId: product.id, totalMinor: 201, quantity: 2}]});
  await org.update({name: "Original seller"});
  await org.collection("customers").doc("buyer").set({name: "Original customer"});
  await invoice.set({organizationId: org.id, saleId: sale.id, status: "draft", totalMinor: 201,
    createdAt: new Date(), customerId: "buyer"});
  const issue = {invoiceId: invoice.id, revision: 0};
  const rtn = {saleId: sale.id, productId: product.id, quantity: 1, reason: "Return"};
  await assert.rejects(returnSale(request({...rtn, requestId: "early"})), {code: "failed-precondition"});
  await assert.rejects(issueInvoice(request(issue, "finance-employee")), {code: "permission-denied"});
  await assert.rejects(issueInvoice(request({...issue, revision: 2})), {code: "failed-precondition"});
  const numbers = await Promise.all([issueInvoice(request(issue)), issueInvoice(request(issue))]);
  assert.deepEqual(numbers[0], numbers[1]);
  await org.update({name: "Renamed seller"});
  await org.collection("customers").doc("buyer").update({name: "Renamed buyer"});
  const snapshot = (await listInvoices(request({}))).find((item) => item.id === invoice.id);
  assert.equal(snapshot.sellerName, "Original seller");
  assert.equal(snapshot.buyerName, "Original customer");
  assert.ok(snapshot.issuedAt > 0);
  const partial = request({...rtn, requestId: "partial"});
  assert.deepEqual(await returnSale(partial), await returnSale(partial));
  assert.equal((await invoice.get()).get("creditedMinor"), 100);
  await returnSale(request({...rtn, requestId: "remainder"}));
  await assert.rejects(returnSale(request({...rtn, requestId: "excess"})), {code: "invalid-argument"});
  assert.equal((await invoice.get()).get("creditedMinor"), 201);
  assert.equal((await invoice.collection("creditNotes").get()).size, 2);
  assert.equal((await product.get()).get("stockQuantity"), 3);
});
test("GST issue, credit notes and register reconcile and protect workspace data", async () => {
  const sale = org.collection("sales").doc("gst-sale");
  const invoice = org.collection("invoices").doc(sale.id);
  const product = org.collection("products").doc("gst-product");
  const customer = org.collection("customers").doc("gst-buyer");
  const line = {
    productId: product.id, productName: "GST item", quantity: 2,
    unitPriceMinor: 101, discountMinor: 0, taxBasisPoints: 2500,
    taxableMinor: 202, taxMinor: 51, totalMinor: 253,
  };
  await product.set({organizationId: org.id, name: "GST item", sku: "gst",
    schemaVersion: 1, version: 1, isArchived: false, stockQuantity: 1,
    purchasePriceMinor: 10, sellingPriceMinor: 101, lowStockThreshold: 0});
  await customer.set({organizationId: org.id, name: "Registered buyer",
    billingAddress: "Directory billing address", gstin: "27AAPFU0939F1ZV"});
  await sale.set({organizationId: org.id, invoiceId: invoice.id, status: "completed",
    paymentMethod: "cash", financeStatus: "posted", schemaVersion: 2, lines: [line]});
  await invoice.set({organizationId: org.id, saleId: sale.id, status: "draft",
    totalMinor: line.totalMinor, taxableMinor: line.taxableMinor, taxMinor: line.taxMinor,
    lines: [line], createdAt: new Date(), customerId: customer.id});
  const draft = (await listInvoices(request({}))).find((item) => item.id === invoice.id);
  assert.deepEqual(draft.gstBuyer, {name: "Registered buyer",
    address: "Directory billing address", gstin: "27AAPFU0939F1ZV"});
  const gst = {sellerName: "Registered seller", sellerGstin: "27AAPFU0939F1ZV",
    sellerAddress: "Supplier address", buyerName: "Registered buyer",
    buyerAddress: "Billing address", deliveryAddress: "Delivery address",
    buyerGstin: "27AAPFU0939F1ZV", stateCode: "27", domesticForwardCharge: true,
    lines: [{hsn: "6109", unit: "PCS"}]};
  const issue = {invoiceId: invoice.id, revision: 0, gst};
  const interstate = buildGstInvoice(gstInvoiceDetails({...gst, stateCode: "29"}),
    {lines: [line], ...line});
  assert.equal(interstate.igstMinor, 51);
  assert.equal(interstate.cgstMinor, 0);
  const unionTerritory = buildGstInvoice({
    ...gstInvoiceDetails(gst), stateCode: "04", sellerGstin: "04AAPFU0939F1ZV",
  }, {lines: [line], ...line});
  assert.equal(unionTerritory.localTax, "UTGST");
  assert.equal(unionTerritory.localMinor, 26);
  await assert.rejects(issueInvoice(request(issue, "finance-employee")),
    {code: "permission-denied"});
  await assert.rejects(issueInvoice(request({...issue, gst: {...gst,
    sellerGstin: "27AAPFU0939F1ZX"}})), {code: "invalid-argument"});
  const [first, replay] = await Promise.all([
    issueInvoice(request(issue)), issueInvoice(request(issue)),
  ]);
  assert.deepEqual(first, replay);
  assert.match(first.number, /^T\/\d{4}\/\d{8}$/);
  await assert.rejects(issueInvoice(request({...issue, gst: {...gst,
    stateCode: "29"}})), {code: "already-exists"});
  const document = (await listInvoices(request({}))).find((item) => item.id === invoice.id);
  assert.equal(document.gst.cgstMinor, 25);
  assert.equal(document.gst.localMinor, 26);
  const rtn = {saleId: sale.id, productId: product.id, quantity: 1, reason: "Damaged"};
  const partial = request({...rtn, requestId: "gst-partial"});
  assert.deepEqual(await returnSale(partial), await returnSale(partial));
  await returnSale(request({...rtn, requestId: "gst-remainder"}));
  const creditRequest = {creditNotesFor: invoice.id};
  await assert.rejects(listInvoices(request(creditRequest, "finance-employee")),
    {code: "permission-denied"});
  const credits = await listInvoices(request(creditRequest));
  assert.equal(credits.notes.length, 2);
  for (const note of credits.notes) {
    assert.match(note.number, /^CN\/\d{4}\/\d{8}$/);
    assert.equal(note.amountMinor, note.gst.taxableMinor + note.gst.taxMinor);
  }
  for (const key of ["taxableMinor", "taxMinor", "cgstMinor", "localMinor"]) {
    assert.equal(credits.notes.reduce((sum, note) => sum + note.gst[key], 0),
      document.gst[key]);
  }
  const registerRequest = {gstRegister: {
    start: Date.now() - 86400000, end: Date.now() + 86400000,
  }};
  await assert.rejects(listInvoices(request(registerRequest, "finance-employee")),
    {code: "permission-denied"});
  const register = await listInvoices(request(registerRequest));
  assert.deepEqual(register.documents.map((row) => row.type),
    ["Invoice", "Credit note", "Credit note"]);
  assert.equal(register.documents[1].originalNumber, first.number);
  assert.ok(register.documents.every((row) => row.buyerName === gst.buyerName));
});

test("consumer GST export resolves legacy note origins outside the return period", async () => {
  const gstin = "27AAPFU0939F1ZV";
  const issuedAt = new Date("2024-07-31T18:30:00.000Z");
  const notedAt = new Date("2025-01-08T06:00:00.000Z");
  const invoice = org.collection("invoices").doc("consumer-gst-original");
  const receipt = org.collection("saleReturns").doc("consumer-gst-return");
  const credit = org.collection("outwardGstDocuments").doc("C-" + receipt.id);
  const gst = {sellerGstin: gstin, buyerGstin: null, stateCode: "29"};
  const number = "CN/2024/00000100";
  await Promise.all([
    org.update({gstin}),
    invoice.set({organizationId: org.id, invoiceNumber: "T/2024/00000100",
      status: "issued", totalMinor: 15000000, gst, issuedAt}),
    receipt.set({organizationId: org.id, invoiceId: invoice.id,
      creditNoteNumber: number}),
    credit.set({organizationId: org.id, type: "Credit note", number,
      originalNumber: "T/2024/00000100", date: notedAt, ...gst}),
  ]);
  const range = {start: notedAt.getTime() - 1, end: notedAt.getTime() + 1};
  const origins = {gstRegister: {...range, includeConsumerCreditOrigins: true}};
  const plain = await listInvoices(request({gstRegister: range}));
  assert.equal(plain.documents[0].originalInvoiceTotalMinor, undefined);
  await assert.rejects(listInvoices(request(origins, "finance-employee")),
    {code: "permission-denied"});
  const enriched = await listInvoices(request(origins));
  assert.equal(enriched.documents[0].originalInvoiceTotalMinor, 15000000);
  assert.equal(enriched.documents[0].originalInvoiceDate, issuedAt.getTime());
  await receipt.update({organizationId: "another-workspace"});
  await assert.rejects(listInvoices(request(origins)),
    {code: "failed-precondition"});
  await credit.delete();
});

test("invoice history paginates tied creation dates without duplicates", async () => {
  const batch = db.batch();
  const createdAt = new Date();
  for (let index = 0; index < 102; index++) {
    const id = "invoice-page-" + String(index).padStart(3, "0");
    batch.set(org.collection("invoices").doc(id), {
      organizationId: org.id, saleId: id, createdAt, status: "draft",
      draftNumber: id, totalMinor: 0, taxMinor: 0, lines: [],
    });
  }
  await batch.commit();
  const first = await listInvoices(request({}));
  const cursor = first[99].id;
  const earlier = await listInvoices(request({afterInvoice: cursor}));
  assert.equal(first.length, 100);
  const ids = [...first, ...earlier].map((record) => record.id);
  assert.equal(new Set(ids).size, ids.length);
  assert.equal(ids.filter((id) => id.startsWith("invoice-page-")).length, 102);
  await assert.rejects(listInvoices(request({afterInvoice: "missing"})),
    {code: "invalid-argument"});
});

test("journal recovery closes outstanding requests without double posting", async () => {
  const lines = [
    {accountId: "cash", debitMinor: 55, creditMinor: 0},
    {accountId: "revenue", debitMinor: 0, creditMinor: 55},
  ];
  const input = {id: "journal-recovery-" + Date.now(), memo: "Recovery", lines};
  const recovery = request({id: input.id});
  await assert.rejects(resolveJournal(request({id: input.id}, "finance-employee")),
    {code: "permission-denied"});
  const [posting, resolution] = await Promise.allSettled([
    postJournal(request(input)),
    resolveJournal(recovery),
  ]);
  assert.equal(resolution.status, "fulfilled");
  assert.deepEqual(await resolveJournal(recovery), resolution.value);
  if (resolution.value.status === "recorded") {
    assert.equal(posting.status, "fulfilled");
    assert.deepEqual(await postJournal(request(input)), posting.value);
  } else {
    assert.equal(resolution.value.status, "closed");
    assert.equal(posting.status, "rejected");
    assert.equal(posting.reason.code, "failed-precondition");
    await assert.rejects(postJournal(request(input)), {code: "failed-precondition"});
  }

  const confirmed = {...input, id: input.id + "-confirmed"};
  await postJournal(request(confirmed));
  assert.deepEqual(await resolveJournal(request({id: confirmed.id})),
    {status: "recorded"});
  const abandoned = {...input, id: input.id + "-abandoned"};
  assert.deepEqual(await resolveJournal(request({id: abandoned.id})), {status: "closed"});
  await assert.rejects(postJournal(request(abandoned)), {code: "failed-precondition"});
});
