const test = require("node:test");
const assert = require("node:assert/strict");
const {returnEntitlement} = require("../lib/sales/sales.returnTotals");
test("full return", () => assert.equal(returnEntitlement(100, 3, 0, 3), 100));
test("partial returns reconcile exactly", () => {
  assert.deepEqual([0, 1, 2].map(i => returnEntitlement(100, 3, i, 1)),
    [33, 33, 34]);
});
test("reject over-return", () => assert.throws(() => returnEntitlement(100, 3, 2, 2)));
test("reject fractional units", () => assert.throws(() => returnEntitlement(100, 3, 0, 0.5)));
