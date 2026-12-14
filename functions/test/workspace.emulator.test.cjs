const assert = require("node:assert/strict");
const {before, after, test} = require("node:test");

if (!process.env.FIRESTORE_EMULATOR_HOST ||
    process.env.GCLOUD_PROJECT !== "demo-nexu") {
  throw new Error("Run with the demo-nexu Firestore emulator.");
}

const {getApp, deleteApp} = require("firebase-admin/app");
const {db} = require("../lib/core/firebase");
const {createInvitation, respondToInvitation} =
  require("../lib/workspace/workspace.invitations");
const {listMembers, updateMember, offerOwnership, resolveOwnership} =
  require("../lib/workspace/workspace.members");

const suffix = Date.now();
const org = db.collection("organizations").doc(`invites-${suffix}`);
const owner = `owner-${suffix}`;
const admin = `admin-${suffix}`;
const guest = `guest-${suffix}`;
const other = `other-${suffix}`;
const request = (uid, data) => ({
  auth: {uid, token: {email: `${uid}@example.test`, email_verified: true}},
  data,
});

before(async () => {
  await org.set({ownerId: owner, status: "active"});
  await Promise.all([
    [owner, "owner"], [admin, "admin"],
  ].map(([userId, role]) => org.collection("members").doc(userId).set({
    organizationId: org.id, userId, role, status: "active",
  })));
});
after(async () => {
  try {
    const invites = await db.collection("invitations")
      .where("organizationId", "==", org.id).get();
    await Promise.all(invites.docs.map((doc) => doc.ref.delete()));
    await db.recursiveDelete(org);
    await db.doc(`users/${guest}/memberships/${org.id}`).delete();
  } finally {
    await deleteApp(getApp());
  }
});

test("invite acceptance atomically creates only the verified recipient membership",
  async () => {
    const {code} = await createInvitation(request(owner, {
      organizationId: org.id, email: `${guest}@example.test`, role: "employee",
    }));
    await assert.rejects(respondToInvitation(request(other, {
      code, accept: true,
    })), {code: "permission-denied"});
    const reply = await respondToInvitation(request(guest, {code, accept: true}));
    assert.deepEqual(await respondToInvitation(
      request(guest, {code, accept: true})
    ), reply);
    assert.equal(reply.status, "accepted");
    const member = await org.collection("members").doc(guest).get();
    assert.equal(member.get("role"), "employee");
    assert.equal(member.get("status"), "active");
    assert.equal((await db.doc(`users/${guest}/memberships/${org.id}`).get())
      .get("organizationId"), org.id);
    assert.equal((await org.collection("members").doc(other).get()).exists, false);
  });

test("admin cannot grant admin and declining creates no membership", async () => {
  const input = {organizationId: org.id, email: `${other}@example.test`};
  await assert.rejects(createInvitation(request(admin, {
    ...input, role: "admin",
  })), {code: "permission-denied"});
  const {code} = await createInvitation(request(admin, {
    ...input, role: "manager",
  }));
  const response = await respondToInvitation(request(other, {code, accept: false}));
  assert.equal(response.status, "rejected");
  await assert.rejects(respondToInvitation(request(other, {
    code, accept: true,
  })), {code: "permission-denied"});
  assert.equal((await org.collection("members").doc(other).get()).exists, false);
});

test("verified owners and admins can manage only eligible workspace members", async () => {
  const member = org.collection("members").doc(guest);
  const input = {organizationId: org.id, memberId: guest,
    revision: 0, role: "manager", status: "suspended"};
  const initial = await listMembers(request(owner, input));
  assert.equal(initial.members.find(row => row.id === guest).canManage, true);
  assert.equal(initial.members.find(row => row.id === owner).canManage, false);
  await assert.rejects(listMembers(request(guest, input)), {code: "permission-denied"});
  await assert.rejects(updateMember(request(admin, {...input, role: "admin"})), {code: "permission-denied"});
  await assert.rejects(updateMember(request(admin, {...input, memberId: owner})), {code: "permission-denied"});
  await assert.rejects(updateMember(request(owner, {...input, memberId: owner})), {code: "permission-denied"});
  await assert.rejects(updateMember(request(owner, {...input, organizationId: "other-org"})), {code: "permission-denied"});
  await updateMember(request(admin, input));
  await updateMember(request(admin, input));
  assert.equal((await member.get()).get("status"), "suspended");
  assert.equal((await member.get()).get("role"), "manager");
  assert.equal((await member.get()).get("accessRevision"), 1);
  await assert.rejects(updateMember(request(owner, {...input, status: "active"})), {code: "failed-precondition"});
  await updateMember(request(owner, {...input, status: "active", revision: 1}));
  assert.equal((await member.get()).get("status"), "active");
  assert.equal((await org.collection("audit_logs").get()).size, 2);
  assert.equal((await db.doc(`users/${guest}/memberships/${org.id}`).get()).exists, true);
});

test("member paging skips invalid identities and preserves the cursor", async () => {
  const batch = db.batch();
  for (let index = 0; index < 26; index++) {
    const id = "staff-" + String(index).padStart(2, "0");
    batch.create(org.collection("members").doc(id), {
      userId: id, organizationId: org.id, role: "employee", status: "active",
    });
  }
  batch.create(org.collection("members").doc("staff-invalid"), {
    userId: "mismatched", organizationId: "other",
    role: "employee", status: "active",
  });
  await batch.commit();
  const first = await listMembers(request(admin, {organizationId: org.id}));
  assert.ok(first.next);
  const next = await listMembers(request(admin, {
    organizationId: org.id, after: first.next,
  }));
  const ids = [...first.members, ...next.members].map((entry) => entry.id);
  assert.equal(next.next, null);
  assert.equal(ids.length, 29);
  assert.equal(new Set(ids).size, ids.length);
  assert.equal(ids.includes("staff-invalid"), false);
});

test("removal revokes discovery and requires a fresh invitation to rejoin", async () => {
  const member = org.collection("members").doc(guest);
  const before = (await member.get()).data();
  const invite = () => createInvitation(request(owner, {
    organizationId: org.id, email: `${guest}@example.test`, role: "employee",
  }));
  const old = await invite();
  const input = {organizationId: org.id, memberId: guest,
    revision: before.accessRevision, role: before.role, status: "removed"};
  const first = await updateMember(request(owner, input));
  assert.deepEqual(await updateMember(request(owner, input)), first);
  assert.equal((await member.get()).get("status"), "removed");
  const discovery = db.doc(`users/${guest}/memberships/${org.id}`);
  assert.equal((await discovery.get()).exists, false);
  const roster = await listMembers(request(owner, input));
  assert.equal(roster.members.some(row => row.id === guest), false);
  await assert.rejects(updateMember(request(owner, {...input, status: "active"})),
    {code: "permission-denied"});
  await assert.rejects(respondToInvitation(request(guest, {code: old.code, accept: true})),
    {code: "already-exists"});
  const fresh = await invite();
  const reply = await respondToInvitation(request(guest, {code: fresh.code, accept: true}));
  assert.equal(reply.status, "accepted");
  assert.equal((await member.get()).get("status"), "active");
  assert.equal((await member.get()).get("role"), "employee");
  assert.equal((await member.get()).get("accessRevision"), before.accessRevision + 2);
  assert.equal((await discovery.get()).exists, true);
  await assert.rejects(updateMember(request(owner, input)),
    {code: "permission-denied"});
  await assert.rejects(updateMember(request(owner, {...input, role: "employee"})),
    {code: "failed-precondition"});
});

test("ownership requires recipient consent and updates both member roles atomically", async () => {
  const targetOrg = db.collection("organizations").doc("ownership-" + suffix);
  const members = targetOrg.collection("members");
  const makeRequest = (uid, input = {}) =>
    request(uid, {organizationId: targetOrg.id, ...input});
  await targetOrg.set({ownerId: owner, status: "active"});
  try {
    const role = (userId, value) => members.doc(userId).set({
      organizationId: targetOrg.id, userId, role: value, status: "active",
    });
    await Promise.all([role(owner, "owner"), role(admin, "admin"), role(other, "admin")]);
    const input = {memberId: admin, revision: 0};
    await assert.rejects(offerOwnership(makeRequest(admin, input)),
      {code: "permission-denied"});
    const {id} = await offerOwnership(makeRequest(owner, input));
    assert.equal((await offerOwnership(makeRequest(owner, input))).id, id);
    assert.equal((await listMembers(makeRequest(owner))).ownershipOffer.direction, "sent");
    assert.equal((await listMembers(makeRequest(admin))).ownershipOffer.direction, "received");
    assert.equal((await listMembers(makeRequest(other))).ownershipOffer, null);
    const acceptance = {offerId: id, decision: "accept"};
    await assert.rejects(resolveOwnership(makeRequest(other, acceptance)),
      {code: "permission-denied"});
    await assert.rejects(resolveOwnership(makeRequest(owner, acceptance)),
      {code: "permission-denied"});
    await members.doc(admin).update({accessRevision: 1});
    await assert.rejects(resolveOwnership(makeRequest(admin, acceptance)),
      {code: "failed-precondition"});
    assert.equal((await targetOrg.get()).get("ownerId"), owner);
    await resolveOwnership(makeRequest(owner, {...acceptance, decision: "cancel"}));
    const next = await offerOwnership(makeRequest(owner, {...input, revision: 1}));
    assert.notEqual(next.id, id);
    const acceptNext = makeRequest(admin, {...acceptance, offerId: next.id});
    await resolveOwnership(acceptNext);
    assert.deepEqual(await resolveOwnership(acceptNext), {success: true});
    assert.equal((await targetOrg.get()).get("ownerId"), admin);
    assert.equal((await members.doc(owner).get()).get("role"), "admin");
    assert.equal((await members.doc(admin).get()).get("role"), "owner");
    assert.equal((await members.doc(admin).get()).get("accessRevision"), 2);
    await assert.rejects(offerOwnership(makeRequest(owner, {
      memberId: other, revision: 0,
    })), {code: "permission-denied"});
    assert.equal((await targetOrg.collection("audit_logs").get()).size, 2);
  } finally {
    await db.recursiveDelete(targetOrg);
  }
});
