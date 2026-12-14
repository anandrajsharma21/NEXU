const assert = require("node:assert/strict");
const {test} = require("node:test");
const {randomUUID} = require("node:crypto");
const project = "demo-nexu";
if (process.env.GCLOUD_PROJECT !== project ||
    !process.env.FIRESTORE_EMULATOR_HOST ||
    !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error("Run with the Auth, Firestore and Functions emulators.");
}
const {deleteApp, getApp} = require("firebase-admin/app");
const {auth, db} = require("../lib/core/firebase");
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST ?? "127.0.0.1:5001";
const endpoint = `http://${functionsHost}/demo-nexu/us-central1`;
const authEndpoint = "http://" + process.env.FIREBASE_AUTH_EMULATOR_HOST +
  "/identitytoolkit.googleapis.com/v1/accounts";

async function post(url, body, token) {
  const response = await fetch(url, {
    method: "POST",
    headers: {"Content-Type": "application/json",
      ...(token ? {Authorization: "Bearer " + token} : {})},
    body: JSON.stringify(body),
  });
  return {status: response.status, body: await response.json()};
}

test("inventory callable enforces unique SKU and atomic stock changes", async () => {
  const organizationId = "inventory-" + randomUUID();
  const email = organizationId + "@example.test";
  const password = "emulator-only-password";
  const org = db.collection("organizations").doc(organizationId);
  const {body: signup} = await post(authEndpoint + ":signUp?key=demo",
    {email, password, returnSecureToken: true});
  const uid = signup.localId;
  assert.ok(uid);
  try {
    await org.set({ownerId: uid, status: "active"});
    await org.collection("members").doc(uid).set({
      organizationId, userId: uid, role: "owner", status: "active",
    });
    const product = {name: "Keyboard", sku: "KB-1",
      purchasePriceMinor: 100, sellingPriceMinor: 200, lowStockThreshold: 2};
    const create = {organizationId, productId: "p1", requestId: "create1", product};
    assert.equal((await post(endpoint + "/inventoryCreateProduct",
      {data: create}, signup.idToken)).status, 403);
    await auth.updateUser(uid, {emailVerified: true});
    const {body: signin} = await post(authEndpoint + ":signInWithPassword?key=demo",
      {email, password, returnSecureToken: true});
    assert.ok(signin.idToken);
    const call = (name, data) => post(endpoint + "/" + name,
      {data: {organizationId, ...data}}, signin.idToken);
    const created = await call("inventoryCreateProduct", create);
    assert.equal(created.status, 200);
    assert.deepEqual(await call("inventoryCreateProduct", create), created);
    const duplicate = await call("inventoryCreateProduct", {
      ...create, productId: "p2", requestId: "create2",
      product: {...product, sku: " kb-1 "},
    });
    assert.equal(duplicate.status, 409);
    const adjust = (requestId, type, quantity) => call("inventoryAdjustStock",
      {productId: "p1", requestId, type, quantity, reason: "Test"});
    const incoming = await Promise.all([
      adjust("in1", "stockIn", 10), adjust("in1", "stockIn", 10),
    ]);
    assert.ok(incoming.every((r) => r.status === 200));
    assert.deepEqual(incoming[0], incoming[1]);
    const outgoing = await Promise.all([
      adjust("out1", "stockOut", 7), adjust("out2", "stockOut", 7),
    ]);
    assert.deepEqual(outgoing.map((r) => r.status).sort(), [200, 400]);
    assert.equal((await org.collection("products").doc("p1").get())
      .get("stockQuantity"), 3);
    assert.equal((await org.collection("stock_movements").get()).size, 2);
    assert.equal((await adjust("in1", "stockIn", 11)).status, 409);
    const warehouse = await call("warehouseCreate", {name: "West"});
    const west = warehouse.body.result.id;
    const transfer = {from: "default", to: west, productId: "p1",
      quantity: 3, requestId: "transfer1"};
    const first = await call("warehouseTransfer", transfer);
    assert.equal(first.status, 200, JSON.stringify(first.body));
    assert.deepEqual(await call("warehouseTransfer", transfer), first);
    const balances = await call("warehouseBalances", {productId: "p1"});
    assert.deepEqual(balances.body.result.map((row) => row.quantity), [0, 3]);
    assert.equal((await adjust("empty-default", "stockOut", 1)).status, 400);
    assert.equal((await call("warehouseTransfer", {...transfer,
      requestId: "return1", from: west, to: "default", quantity: 2})).status, 200);
    assert.deepEqual((await call("warehouseBalances", {productId: "p1"}))
      .body.result.map((row) => row.quantity), [2, 1]);
  } finally {
    await db.recursiveDelete(org);
    await auth.deleteUser(uid);
    await deleteApp(getApp());
  }
});
