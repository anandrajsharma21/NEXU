const assert = require("node:assert/strict");
const {after, before, test} = require("node:test");

if (!process.env.FIRESTORE_EMULATOR_HOST ||
    process.env.GCLOUD_PROJECT !== "demo-nexu") {
  throw new Error("Run with the demo-nexu Firestore emulator.");
}

const {getApp, deleteApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {exportWorkspace} = require("../lib/workspace/workspace.export");

const org = db.collection("organizations").doc("export-" + Date.now());
const other = db.collection("organizations").doc(org.id + "-other");
const request = (uid, data = {}, verified = true) => ({
  auth: {uid, token: {email_verified: verified}},
  data: {organizationId: org.id, section: "directory", ...data},
});

before(async () => {
  const batch = db.batch();
  for (const [workspace, ownerId] of [[org, "owner"], [other, "other"]]) {
    batch.set(workspace, {ownerId, status: "active"});
    batch.set(workspace.collection("members").doc(ownerId), {
      userId: ownerId, organizationId: workspace.id,
      role: "owner", status: "active",
    });
  }
  batch.set(org.collection("members").doc("admin"), {
    userId: "admin", organizationId: org.id, role: "admin", status: "active",
  });
  for (let index = 0; index < 11; index++) {
    batch.set(org.collection("customers").doc(String(index).padStart(2, "0")),
      {name: "Demo customer " + index, organizationId: org.id});
  }
  batch.set(other.collection("customers").doc("other-customer"),
    {name: "Other workspace customer", organizationId: other.id});
  await batch.commit();
});

after(async () => {
  try {
    await Promise.all([db.recursiveDelete(org), db.recursiveDelete(other)]);
  } finally {
    await deleteApp(getApp());
  }
});

test("owner exports every page of the selected section from one workspace",
  async () => {
    const {json} = await exportWorkspace(request("owner"));
    const result = JSON.parse(json);
    assert.equal(result.schemaVersion, 1);
    assert.equal(result.organizationId, org.id);
    assert.equal(result.section, "directory");
    assert.deepEqual(Object.keys(result.records), ["customers", "suppliers"]);
    assert.equal(result.records.customers.length, 11);
    assert.equal(result.records.customers[10].id, "10");
    assert.equal(result.records.suppliers.length, 0);
    assert.ok(result.records.customers.every(
      (item) => item.data.organizationId === org.id));
  });

test("export rejects unauthorized workspaces, roles and collection names",
  async () => {
    await assert.rejects(exportWorkspace(request("admin")),
      {code: "permission-denied"});
    await assert.rejects(exportWorkspace(request("owner", {}, false)),
      {code: "permission-denied"});
    await assert.rejects(exportWorkspace(request("owner", {
      organizationId: other.id,
    })), {code: "permission-denied"});
    for (const section of ["__proto__", "invitations", "employees"]) {
      await assert.rejects(exportWorkspace(request("owner", {section})),
        {code: "invalid-argument"});
    }
  });

test("invalid workspace data fails the export instead of leaking a record",
  async () => {
    const ref = org.collection("customers").doc("incorrect-workspace");
    await ref.set({organizationId: other.id});
    try {
      await assert.rejects(exportWorkspace(request("owner")),
        {code: "failed-precondition"});
    } finally {
      await ref.delete();
    }
  });

test("owner exports workforce and invoice children with their parent IDs",
  async () => {
    const batch = db.batch();
    const employee = org.collection("employees").doc("E-1");
    const invoice = org.collection("invoices").doc("invoice");
    const month = org.collection("monthlyExpenseBudgets").doc("2026-12");
    batch.set(employee, {organizationId: org.id, name: "Demo worker"});
    batch.set(employee.collection("attendance").doc("2026-12-15"),
      {status: "present"});
    batch.set(employee.collection("payroll").doc("2026-12"),
      {netMinor: 8000, currency: "INR"});
    batch.set(invoice, {organizationId: org.id, status: "issued"});
    batch.set(invoice.collection("creditNotes").doc("note"),
      {organizationId: org.id, invoiceId: invoice.id, amountMinor: 300});
    batch.set(invoice.collection("commercialCorrections").doc("1"),
      {organizationId: org.id, invoiceId: invoice.id, reference: "Order 12"});
    batch.set(month, {organizationId: org.id, budgetMinor: 1000});
    batch.set(month.collection("categoryBudgets").doc("supplies"),
      {organizationId: org.id, budgetMinor: 600});
    await batch.commit();

    const records = async (section) =>
      JSON.parse((await exportWorkspace(request("owner", {section}))).json).records;
    const workforce = await records("workforce");
    assert.deepEqual(workforce.payroll, [
      {id: "2026-12", parentId: "E-1", data: {netMinor: 8000, currency: "INR"}},
    ]);
    assert.equal(workforce.attendance[0].parentId, "E-1");
    const commerce = await records("commerce");
    assert.equal(commerce.creditNotes[0].parentId, "invoice");
    assert.equal(commerce.commercialCorrections[0].data.reference, "Order 12");
    assert.equal((await records("finance")).categoryBudgets[0].parentId, "2026-12");
    await assert.rejects(exportWorkspace(request("admin", {section: "workforce"})),
      {code: "permission-denied"});
    await invoice.collection("creditNotes").doc("note").update({invoiceId: "wrong"});
    await assert.rejects(records("commerce"), {code: "failed-precondition"});
  });

test("paged export crosses 1000 records at one snapshot and checks current access", async () => {
  const customers = org.collection("customers");
  const add = (start, end) => {
    const batch = db.batch();
    for (let index = start; index < end; index++) {
      batch.set(customers.doc("bulk-" + String(index).padStart(4, "0")),
        {organizationId: org.id, name: "Original"});
    }
    return batch.commit();
  };
  await add(0, 400);
  await add(400, 800);
  await add(800, 1001);
  const first = await exportWorkspace(request("owner", {paged: true}));
  assert.deepEqual(first.collections, ["customers", "suppliers"]);
  const firstRows = JSON.parse(first.json).customers;
  assert.equal(firstRows.length, 100);
  assert.ok(first.next);

  const member = org.collection("members").doc("owner");
  await member.update({status: "suspended"});
  try {
    await assert.rejects(exportWorkspace(request("owner", {
      paged: true, continuation: first.next,
    })), {code: "permission-denied"});
  } finally {
    await member.update({status: "active"});
  }
  await assert.rejects(exportWorkspace(request("owner", {
    section: "inventory", paged: true, continuation: first.next,
  })), {code: "invalid-argument"});
  await Promise.all([
    customers.doc("bulk-0999").update({name: "Updated"}),
    customers.doc("bulk-0700").delete(),
    customers.doc("bulk-extra").set({organizationId: org.id}),
  ]);
  const all = [...firstRows];
  let next = first.next;
  for (let index = 0; next !== null && index < 20; index++) {
    const page = await exportWorkspace(request("owner", {
      paged: true, continuation: next,
    }));
    assert.equal(page.exportedAt, first.exportedAt);
    all.push(...(JSON.parse(page.json).customers ?? []));
    next = page.next;
  }
  assert.equal(next, null);
  assert.equal(all.length, 1012);
  assert.equal(new Set(all.map((row) => row.id)).size, 1012);
  assert.equal(all.find((row) => row.id === "bulk-0999").data.name, "Original");
  assert.ok(all.some((row) => row.id === "bulk-0700"));
  assert.ok(!all.some((row) => row.id === "bulk-extra"));
});

test("paged workspace export preserves parent IDs across child pages", async () => {
  const employee = org.collection("employees").doc("E-2");
  const batch = db.batch();
  batch.set(employee, {organizationId: org.id});
  for (let index = 0; index < 105; index++) {
    batch.set(employee.collection("payroll").doc(String(index).padStart(3, "0")),
      {netMinor: 100 * index});
  }
  await batch.commit();
  const payroll = [];
  let next;
  for (let index = 0; next !== null && index < 8; index++) {
    const page = await exportWorkspace(request("owner", {
      section: "workforce", paged: true, continuation: next,
    }));
    payroll.push(...(JSON.parse(page.json).payroll ?? []));
    next = page.next;
  }
  assert.equal(next, null);
  const exported = payroll.filter((row) => row.parentId === employee.id);
  assert.equal(exported.length, 105);
  assert.equal(new Set(exported.map((row) => row.id)).size, 105);
});
