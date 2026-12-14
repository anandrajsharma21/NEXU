const assert = require("node:assert/strict");
const {test} = require("node:test");

const project = "demo-nexu";
if (process.env.GCLOUD_PROJECT !== project ||
    !process.env.FIRESTORE_EMULATOR_HOST ||
    !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error("Run with the Auth, Firestore and Functions emulators.");
}

const {deleteApp, getApp} = require("firebase-admin/app");
const {auth, db} = require("../lib/core/firebase");
const authEndpoint =
  `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}` +
  "/identitytoolkit.googleapis.com/v1/accounts";
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST ?? '127.0.0.1:5001';
const functionsEndpoint = `http://${functionsHost}/${project}/us-central1`;

async function post(url, body, token) {
  const response = await fetch(url, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      ...(token ? {Authorization: `Bearer ${token}`} : {}),
    },
    body: JSON.stringify(body),
  });
  return {status: response.status, body: await response.json()};
}

test("a verified owner can post through the public callable boundary", async () => {
  const suffix = Date.now();
  const email = `callable-${suffix}@example.test`;
  const password = "emulator-only-password";
  const organizationId = `callable-${suffix}`;
  const org = db.collection("organizations").doc(organizationId);
  const {body: signup} = await post(`${authEndpoint}:signUp?key=demo`, {
    email, password, returnSecureToken: true,
  });
  const uid = signup.localId;
  assert.ok(uid);

  try {
    await org.set({ownerId: uid, status: "active"});
    await org.collection("members").doc(uid).set({
      organizationId, userId: uid, role: "owner", status: "active",
    });
    const input = {
      data: {
        organizationId, accountId: "drawer", name: "Cash drawer", type: "cash",
        openingBalanceMinor: 12345, currency: "INR",
      },
    };
    const url = `${functionsEndpoint}/financeCreateAccount`;
    const unverified = await post(url, input, signup.idToken);
    assert.equal(unverified.status, 403);
    assert.equal(unverified.body.error.status, "PERMISSION_DENIED");

    await auth.updateUser(uid, {emailVerified: true});
    const {body: signIn} = await post(
      `${authEndpoint}:signInWithPassword?key=demo`,
      {email, password, returnSecureToken: true}
    );
    const created = await post(url, input, signIn.idToken);
    assert.equal(created.status, 200);
    assert.deepEqual(created.body.result, {success: true, id: "drawer"});
    assert.deepEqual(await post(url, input, signIn.idToken), created);
    const record = org.collection("financialAccounts").doc("drawer");
    assert.equal((await record.get()).get("currentBalanceMinor"), 12345);
    const renameUrl = `${functionsEndpoint}/financeRenameAccount`;
    const rename = {data: {
      organizationId, accountId: "drawer", requestId: "rename-drawer",
      nameRevision: 0, name: "Petty cash",
    }};
    assert.equal((await post(renameUrl, rename)).status, 401);
    const renamed = await post(renameUrl, rename, signIn.idToken);
    assert.equal(renamed.status, 200);
    assert.deepEqual(await post(renameUrl, rename, signIn.idToken), renamed);
    const account = (await record.get()).data();
    assert.equal(account.name, "Petty cash");
    assert.equal(account.currentBalanceMinor, 12345);
    const recoveryUrl = `${functionsEndpoint}/financeResolveTransaction`;
    const recovery = {data: {organizationId, transactionId: "abandoned"}};
    const closed = await post(recoveryUrl, recovery, signIn.idToken);
    assert.equal(closed.status, 200);
    assert.deepEqual(closed.body.result, {status: "closed"});
    assert.deepEqual(await post(recoveryUrl, recovery, signIn.idToken), closed);

    const journalInput = {data: {organizationId, id: "manual-post"}};
    const journalRecoveryUrl = `${functionsEndpoint}/accountingResolveJournal`;
    assert.equal((await post(journalRecoveryUrl, journalInput)).status, 401);
    const closedJournal = await post(journalRecoveryUrl, journalInput,
      signIn.idToken);
    assert.equal(closedJournal.status, 200);
    assert.deepEqual(closedJournal.body.result, {status: "closed"});
    const lateJournal = await post(`${functionsEndpoint}/accountingPostJournal`, {
      data: {...journalInput.data, memo: "Late submission", lines: [
        {accountId: "cash", debitMinor: 100, creditMinor: 0},
        {accountId: "revenue", debitMinor: 0, creditMinor: 100},
      ]},
    }, signIn.idToken);
    assert.equal(lateJournal.status, 400);
    assert.equal(lateJournal.body.error.status, "FAILED_PRECONDITION");
    assert.equal((await org.collection("journals").doc("manual-post").get()).exists,
      false);
  } finally {
    await db.recursiveDelete(org);
    await auth.deleteUser(uid);
    await deleteApp(getApp());
  }
});
