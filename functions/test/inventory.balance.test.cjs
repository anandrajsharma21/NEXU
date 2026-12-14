const {test} = require("node:test");
const assert = require("node:assert/strict");
const {calculateStock} = require("../lib/inventory/inventory.balance");

test("stock in and out reconcile", () => {
  assert.equal(calculateStock(10, 5, "stockIn"), 15);
  assert.equal(calculateStock(10, 10, "stockOut"), 0);
});
test("insufficient stock is rejected", () => {
  assert.throws(() => calculateStock(2, 3, "stockOut"));
});
test("invalid quantities and types are rejected", () => {
  for (const quantity of [0, -1, 1.5, NaN, Infinity]) {
    assert.throws(() => calculateStock(10, quantity, "stockIn"));
  }
  assert.throws(() => calculateStock(10, 1, "unknown"));
  assert.throws(() => calculateStock(-1, 1, "stockIn"));
});
test("overflow is rejected", () => {
  assert.throws(() => calculateStock(Number.MAX_SAFE_INTEGER, 1, "stockIn"));
});
