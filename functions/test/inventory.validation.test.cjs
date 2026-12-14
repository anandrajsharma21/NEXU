const {test} = require("node:test");
const assert = require("node:assert/strict");
const {normalizeProduct, inventoryKey} = require("../lib/inventory/inventory.validation");

const valid = {
  name: " Keyboard ", sku: " kb-001 ",
  purchasePriceMinor: 10000, sellingPriceMinor: 15000,
  lowStockThreshold: 5,
};

test("normalizes product name and SKU", () => {
  const product = normalizeProduct(valid);
  assert.equal(product.name, "Keyboard");
  assert.equal(product.sku, "KB-001");
  assert.equal(product.categoryId, null);
  assert.equal(product.barcode, null);
});
test("rejects client-controlled stock and workspace fields", () => {
  for (const field of ["stockQuantity", "organizationId", "isArchived", "version"]) {
    assert.throws(() => normalizeProduct({...valid, [field]: 1}));
  }
});
test("rejects invalid prices and thresholds", () => {
  for (const field of ["purchasePriceMinor", "sellingPriceMinor", "lowStockThreshold"]) {
    for (const value of [-1, 1.5, Infinity, "100", Number.MAX_SAFE_INTEGER + 1]) {
      assert.throws(() => normalizeProduct({...valid, [field]: value}));
    }
  }
});
test("rejects invalid names and SKUs", () => {
  for (const sku of ["", "a/b", "a b", "a".repeat(65)]) {
    assert.throws(() => normalizeProduct({...valid, sku}));
  }
  assert.throws(() => normalizeProduct({...valid, name: " "}));
});
test("equivalent normalized SKUs produce identical reservation keys", () => {
  assert.equal(inventoryKey(normalizeProduct(valid).sku),
    inventoryKey(normalizeProduct({...valid, sku: "KB-001"}).sku));
});
