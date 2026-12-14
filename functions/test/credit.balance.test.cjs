const {test} = require('node:test');
const assert = require('node:assert/strict');
const {applySettlement, outstandingMinor} = require('../lib/credit/credit.balance.js');
test('partial and full settlement', () => {
  assert.deepEqual(applySettlement(10000, 2000, 3000), {
    settledMinor: 5000, outstandingMinor: 5000, status: 'partial',
  });
  assert.equal(applySettlement(10000, 5000, 5000).status, 'paid');
});
test('reject invalid amounts and overpayments', () => {
  for (const amount of [0, -1, 1.5, NaN, Infinity, Number.MAX_SAFE_INTEGER + 1]) {
    assert.throws(() => applySettlement(10000, 0, amount));
  }
  assert.throws(() => applySettlement(10000, 9000, 1001));
  assert.throws(() => outstandingMinor(10000, 10001));
});
