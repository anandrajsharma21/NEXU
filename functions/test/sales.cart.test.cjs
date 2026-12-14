const test = require("node:test");
const assert = require("node:assert/strict");
const {normalizeCart, cartTotals} = require("../lib/sales/sales.cart");
const {saleTotals} = require("../lib/sales/sales.totals");
const line = {productId: "product1", quantity: 2,
  discountMinor: 100, taxBasisPoints: 1800};
test("cart accepts valid lines", () => {
  assert.deepEqual(normalizeCart([line]), [line]);
});
test("cart rejects duplicate products", () => {
  assert.throws(() => normalizeCart([line, line]));
});
test("cart rejects empty and oversized orders", () => {
  assert.throws(() => normalizeCart([]));
  assert.throws(() => normalizeCart(Array.from({length: 51},
    (_, i) => ({...line, productId: "product" + i}))));
});
test("cart rejects client supplied prices", () => {
  assert.throws(() => normalizeCart([{...line, unitPriceMinor: 1}]));
});
test("cart rejects invalid quantities and taxes", () => {
  for (const quantity of [0, -1, 1.5]) {
    assert.throws(() => normalizeCart([{...line, quantity}]));
  }
  assert.throws(() => normalizeCart([{...line, taxBasisPoints: 10001}]));
});
test("aggregate totals reconcile", () => {
  const a = saleTotals(2, 1000, 100, 1800);
  const b = saleTotals(1, 500, 0, 0);
  assert.deepEqual(cartTotals([a, b]), {
    grossMinor: 2500, taxableMinor: 2400, taxMinor: 342,
    totalMinor: 2742,
  });
});
