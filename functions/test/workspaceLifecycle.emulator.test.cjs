const assert = require("node:assert/strict");
const {after, test} = require("node:test");

if (process.env.GCLOUD_PROJECT !== "demo-nexu" ||
    !process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Run with the demo-nexu Firestore emulator.");
}

const {getApp, deleteApp} = require("firebase-admin/app");
const {Timestamp} = require("firebase-admin/firestore");
const {db} = require("../lib/core/firebase");
const {exportWorkspace} = require("../lib/workspace/workspace.export");
const {getWorkspaceLifecycle, listArchivedWorkspaces, setWorkspaceArchived} =
  require("../lib/workspace/workspace.lifecycle");

const prefix = "lifecycle-" + Date.now();
const owner = prefix + "-owner";
const admin = prefix + "-admin";
const org = db.collection("organizations").doc(prefix);
const profile = db.collection("users").doc(owner);
const others = [];
const request = (uid, data = {}, verified = true) => ({
  auth: {uid, token: {email_verified: verified}},
  data: {organizationId: org.id, ...data},
});
const member = (uid, workspace, role) => ({
  userId: uid, organizationId: workspace.id, role, status: "active",
});

after(async () => {
  try {
    await Promise.all([org, profile, ...others]
      .map((ref) => db.recursiveDelete(ref)));
  } finally {
    await deleteApp(getApp());
  }
});

test("owner can archive and restore without losing records or memberships",
  async () => {
    const batch = db.batch();
    batch.set(org, {name: "Demo business", status: "active", ownerId: owner});
    batch.set(org.collection("members").doc(owner), member(owner, org, "owner"));
    batch.set(org.collection("members").doc(admin), member(admin, org, "admin"));
    batch.set(profile, {defaultOrganizationId: org.id});
    const product = org.collection("products").doc("demo-product");
    batch.set(product, {stockQuantity: 12});
    const offer = org.collection("ownershipTransfers").doc("current");
    batch.set(offer, {state: "pending",
      expiresAt: Timestamp.fromMillis(Date.now() + 60000)});
    await batch.commit();

    const archive = {archived: true, revision: 0};
    await assert.rejects(setWorkspaceArchived(request(owner, archive)),
      {code: "failed-precondition"});
    await offer.update({state: "cancelled"});
    await assert.rejects(setWorkspaceArchived(request(admin, archive)),
      {code: "permission-denied"});
    await assert.rejects(setWorkspaceArchived(request(owner, archive, false)),
      {code: "permission-denied"});
    assert.deepEqual(await getWorkspaceLifecycle(request(owner)),
      {status: "active", revision: 0});

    const archived = {status: "archived", revision: 1};
    assert.deepEqual(await setWorkspaceArchived(request(owner, archive)), archived);
    assert.deepEqual(await setWorkspaceArchived(request(owner, archive)), archived);
    assert.equal((await profile.get()).get("defaultOrganizationId"), null);
    const discovery = profile.collection("memberships").doc(org.id);
    assert.equal((await discovery.get()).get("lifecycleRevision"), 1);
    assert.equal((await product.get()).get("stockQuantity"), 12);
    await assert.rejects(exportWorkspace(request(owner, {section: "inventory"})),
      {code: "permission-denied"});
    assert.deepEqual(await listArchivedWorkspaces(request(owner)), {
      entries: [{id: org.id, name: "Demo business", revision: 1}], next: null,
    });
    assert.deepEqual((await listArchivedWorkspaces(request(admin))).entries, []);
    await assert.rejects(setWorkspaceArchived(request(owner, {
      archived: false, revision: 0,
    })), {code: "aborted"});
    await profile.update({defaultOrganizationId: "another-workspace"});
    assert.deepEqual(await setWorkspaceArchived(request(owner, {
      archived: false, revision: 1,
    })), {status: "active", revision: 2});
    await assert.rejects(setWorkspaceArchived(request(owner, archive)),
      {code: "aborted"});
    assert.equal((await profile.get()).get("defaultOrganizationId"),
      "another-workspace");
    assert.equal((await discovery.get()).get("lifecycleRevision"), 2);
    assert.equal((await org.collection("members").doc(admin).get()).get("role"),
      "admin");
    assert.equal((await org.collection("audit_logs").get()).size, 2);
    assert.deepEqual((await listArchivedWorkspaces(request(owner))).entries, []);
  });

test("archived workspace discovery paginates and checks stored membership",
  async () => {
    const batch = db.batch();
    for (let index = 0; index < 26; index++) {
      const ref = db.collection("organizations")
        .doc(prefix + "-" + String(index).padStart(2, "0"));
      others.push(ref);
      batch.set(ref, {status: "archived", ownerId: owner, name: "Demo " + index});
      if (index !== 3) {
        batch.set(ref.collection("members").doc(owner), member(owner, ref, "owner"));
      }
    }
    await batch.commit();
    const first = await listArchivedWorkspaces(request(owner));
    assert.equal(first.entries.length, 24);
    assert.equal(first.next, others[24].id);
    const second = await listArchivedWorkspaces(request(owner, {after: first.next}));
    assert.deepEqual(second.entries.map((entry) => entry.id), [others[25].id]);
    assert.equal(second.next, null);
  });
