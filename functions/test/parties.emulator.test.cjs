const {after, before, test} = require('node:test');
const assert = require('node:assert/strict');
if (process.env.GCLOUD_PROJECT !== 'demo-nexu' || !process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('Use the demo-nexu Firestore emulator.');
}
const {db} = require('../lib/core/firebase');
const {deleteApp, getApp} = require('firebase-admin/app');
const {mutateCustomer} = require('../lib/customers/customer.handlers');
const {mutateSupplier} = require('../lib/suppliers/supplier.handlers');
const org = db.collection('organizations').doc();
before(async () => {
  await org.set({status: 'active', ownerId: 'owner'});
  for (const role of ['owner', 'manager', 'employee']) {
    await org.collection('members').doc(role).set({
      organizationId: org.id, userId: role, role, status: 'active',
    });
  }
});
after(async () => {
  try { await db.recursiveDelete(org); } finally { await deleteApp(getApp()); }
});
for (const [party, mutate] of [['customer', mutateCustomer], ['supplier', mutateSupplier]]) {
  test(party + ' retries, version checks, roles and workspace isolation', async () => {
    const data = {organizationId: org.id, action: 'create', [party + 'Id']: 'p',
      requestId: party + '-create', [party]: {name: 'Sample'}};
    const call = (uid, patch = {}) => mutate({auth: {uid, token: {email_verified: true}},
      data: {...data, ...patch}});
    await assert.rejects(call('outsider'), {code: 'permission-denied'});
    await assert.rejects(call('owner', {organizationId: 'another'}), {code: 'permission-denied'});
    if (party === 'supplier') await assert.rejects(call('employee'), {code: 'permission-denied'});
    const uid = party === 'customer' ? 'employee' : 'manager';
    const created = await call(uid);
    assert.deepEqual(await call(uid), created);
    await assert.rejects(call(uid, {[party]: {name: 'Conflict'}}), {code: 'already-exists'});
    const edit = {action: 'edit', requestId: 'edit', expectedVersion: 1, [party]: {name: 'Updated'}};
    await assert.rejects(call('employee', edit), {code: 'permission-denied'});
    assert.equal((await call('manager', edit)).version, 2);
    await assert.rejects(call('manager', {...edit, requestId: 'stale'}), {code: 'aborted'});
    const archive = {...data, action: 'archive', requestId: 'archive', expectedVersion: 2};
    delete archive[party];
    const sendArchive = uid => mutate({auth: {uid, token: {email_verified: true}}, data: archive});
    await assert.rejects(sendArchive('manager'), {code: 'permission-denied'});
    assert.equal((await sendArchive('owner')).version, 3);
    assert.equal((await org.collection(party + 's').doc('p').get()).get('isArchived'), true);
  });
}
