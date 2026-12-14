const assert = require("node:assert/strict");
const {after, test} = require("node:test");
const {randomUUID} = require("node:crypto");
const {deleteApp, getApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {supplierBillKey} = require("../lib/purchases/purchase.bill");
const {backfill} = require("../scripts/backfill-operations.cjs");

if (process.env.GCLOUD_PROJECT !== "demo-nexu" ||
    !/^127\.0\.0\.1:\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST ?? "")) {
  throw new Error("Run against the local demo-nexu emulator.");
}

const org = db.collection("organizations").doc("migration-" + randomUUID());

after(async () => {
  try {
    await db.recursiveDelete(org);
  } finally {
    await deleteApp(getApp());
  }
});

test("catalogue and supplier bill backfills preview, apply and replay safely", async () => {
  await org.set({status: "active"});
  await org.collection("products").doc("legacy").set({
    organizationId: org.id, name: "Legacy product", sku: "LEGACY",
    purchasePriceMinor: 5000, sellingPriceMinor: 8000, stockQuantity: 3,
    lowStockThreshold: 1, isArchived: false, version: 1,
  });
  const legacy = org.collection("purchases").doc("old");
  await legacy.set({organizationId: org.id, supplierId: "supplier",
    reference: " Invoice 9 "});
  const catalogue = org.collection("productCatalogue").doc("legacy");
  const reservation = org.collection("purchaseBillKeys")
    .doc(supplierBillKey("supplier", "invoice 9"));

  assert.equal((await backfill(org.id, "catalogue", false)).pending, 1);
  assert.equal((await backfill(org.id, "supplier-bills", false)).pending, 1);
  assert.equal((await catalogue.get()).exists, false);
  assert.equal((await reservation.get()).exists, false);
  await backfill(org.id, "catalogue", true);
  await backfill(org.id, "supplier-bills", true);
  assert.equal((await catalogue.get()).get("purchasePriceMinor"), undefined);
  assert.equal((await catalogue.get()).get("sellingPriceMinor"), 8000);
  assert.equal((await reservation.get()).get("purchaseId"), legacy.id);
  assert.equal((await backfill(org.id, "catalogue", true)).unchanged, 1);
  assert.equal((await backfill(org.id, "supplier-bills", true)).unchanged, 1);

  await org.collection("purchases").doc("old-duplicate").set({
    organizationId: org.id, supplierId: "supplier", reference: "INVOICE 9",
  });
  assert.deepEqual((await backfill(org.id, "supplier-bills", false)).conflicts,
    ["old-duplicate"]);
});
