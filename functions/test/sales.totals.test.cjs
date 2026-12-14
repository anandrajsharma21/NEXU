const {test} = require("node:test");
const assert = require("node:assert/strict");
const {saleTotals} = require("../lib/sales/sales.totals");

test("calculates discount before tax", () => {
  assert.deepEqual(saleTotals(2, 10000, 1000, 1800), {
    grossMinor: 20000, taxableMinor: 19000,
    taxMinor: 3420, totalMinor: 22420,
  });
});
test("rounds half paise upward", () => {
  assert.equal(saleTotals(1, 5, 0, 1000).taxMinor, 1);
});
test("rejects invalid quantity and excessive discount", () => {
  assert.throws(() => saleTotals(0, 100, 0, 0));
  assert.throws(() => saleTotals(1, 100, 101, 0));
});
test("rejects overflow", () => {
  assert.throws(() => saleTotals(2, Number.MAX_SAFE_INTEGER, 0, 0));
});
