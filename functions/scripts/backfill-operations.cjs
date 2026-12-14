const {isDeepStrictEqual} = require("node:util");
const {FieldPath, FieldValue} = require("firebase-admin/firestore");
const {db} = require("../lib/core/firebase");
const {validateId} = require("../lib/finance/finance.paths");
const {catalogueProduct} = require("../lib/inventory/inventory.catalogue");
const {supplierBillKey} = require("../lib/purchases/purchase.bill");

async function backfill(organizationId, mode, apply) {
  if (process.env.GCLOUD_PROJECT !== "demo-nexu" ||
      !/^127\.0\.0\.1:\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST ?? "")) {
    throw new Error("This checkpoint supports only the local demo-nexu emulator.");
  }
  const org = db.collection("organizations").doc(validateId(organizationId));
  if (!(await org.get()).exists) throw new Error("Workspace does not exist.");
  const catalogue = mode === "catalogue";
  const source = org.collection(catalogue ? "products" : "purchases");
  const destination = org.collection(catalogue ?
    "productCatalogue" : "purchaseBillKeys");
  const results = {unchanged: 0, pending: 0, conflicts: [], invalid: []};
  const seenBills = new Map();
  const ordered = source.orderBy(FieldPath.documentId()).limit(200);
  let page = await ordered.get();

  while (!page.empty) {
    for (const doc of page.docs) {
      if (!catalogue && doc.get("orderLineKey")) continue;
      const inspect = async (tx) => {
        const fresh = await tx.get(doc.ref);
        const data = fresh.data();
        if (!data || data.organizationId !== org.id) return "invalid";
        if (catalogue) {
          const projection = catalogueProduct(data);
          const {name, sku, barcode, categoryId, isArchived, version,
            sellingPriceMinor, stockQuantity, lowStockThreshold} = projection;
          if (typeof name !== "string" || !name.trim() ||
              typeof sku !== "string" || !sku.trim() ||
              (barcode !== null && typeof barcode !== "string") ||
              (categoryId !== null && typeof categoryId !== "string") ||
              typeof isArchived !== "boolean" ||
              !Number.isSafeInteger(version) || version < 1 ||
              ![sellingPriceMinor, stockQuantity, lowStockThreshold]
                .every((value) => Number.isSafeInteger(value) && value >= 0)) {
            return "invalid";
          }
          const target = destination.doc(doc.id);
          const prior = await tx.get(target);
          if (isDeepStrictEqual(prior.data(), projection)) return "unchanged";
          if (apply) tx.set(target, projection);
        } else {
          const {supplierId, reference} = data;
          if (typeof supplierId !== "string" || !supplierId ||
              typeof reference !== "string" || !reference.trim()) return "invalid";
          const key = supplierBillKey(supplierId, reference);
          const firstId = seenBills.get(key);
          if (firstId && firstId !== doc.id) return "conflicts";
          const target = destination.doc(key);
          const prior = await tx.get(target);
          if (prior.exists) {
            return prior.get("purchaseId") === doc.id &&
              prior.get("supplierId") === supplierId ? "unchanged" : "conflicts";
          }
          if (apply) tx.create(target, {
            purchaseId: doc.id, supplierId, createdAt: FieldValue.serverTimestamp(),
          });
        }
        return "pending";
      };
      const outcome = await db.runTransaction(inspect, apply ? undefined : {readOnly: true});
      if (!catalogue && outcome !== "invalid" && outcome !== "conflicts") {
        const {supplierId, reference} = doc.data();
        if (typeof supplierId === "string" && typeof reference === "string") {
          seenBills.set(supplierBillKey(supplierId, reference), doc.id);
        }
      }
      if (outcome === "invalid") results.invalid.push(doc.id);
      else if (outcome === "conflicts") results.conflicts.push(doc.id);
      else results[outcome]++;
    }
    page = await ordered.startAfter(page.docs.at(-1)).get();
  }
  return results;
}

async function main() {
  const [mode, organizationId, option, ...extra] = process.argv.slice(2);
  if (!["catalogue", "supplier-bills"].includes(mode) || !organizationId ||
      (option !== undefined && option !== "--apply") || extra.length) {
    throw new Error("Usage: node scripts/backfill-operations.cjs " +
      "<catalogue|supplier-bills> <organization-id> [--apply]");
  }
  const dryRun = await backfill(organizationId, mode, false);
  console.log(JSON.stringify({mode, dryRun}));
  if (dryRun.conflicts.length || dryRun.invalid.length) {
    process.exitCode = 1;
    return;
  }
  if (option === "--apply") {
    const applied = await backfill(organizationId, mode, true);
    console.log(JSON.stringify({mode, applied}));
    if (applied.conflicts.length || applied.invalid.length) process.exitCode = 1;
  }
}

if (require.main === module) {
  main().catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
  }).finally(() => db.terminate());
}

module.exports = {backfill};
