
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const {
  doc,
  collection,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  writeBatch,
  serverTimestamp,
} = require('firebase/firestore');

const {
  before,
  after,
  beforeEach,
  test,
} = require('node:test');

const fs = require('node:fs');
const path = require('node:path');

const PROJECT_ID = 'demo-nexu';

let testEnv;

// ============================================
// 1. TEST ENVIRONMENT
// ============================================

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,

    firestore: {
      rules: fs.readFileSync(
        path.join(__dirname, '../firestore.rules'),
        'utf8',
      ),
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  if (testEnv) {
    await testEnv.cleanup();
  }
});

// ============================================
// 2. AUTHENTICATION HELPERS
// ============================================

function verifiedUser(uid) {
  return testEnv.authenticatedContext(uid, {
    email: `${uid}@example.com`,
    email_verified: true,
  }).firestore();
}

function unverifiedUser(uid) {
  return testEnv.authenticatedContext(uid, {
    email: `${uid}@example.com`,
    email_verified: false,
  }).firestore();
}

function guestUser() {
  return testEnv
    .unauthenticatedContext()
    .firestore();
}

test('workspace lifecycle state and archival are server controlled', async () => {
  await seedOrganization();
  const db = verifiedUser('owner001');
  const org = doc(db, 'organizations', 'org001');
  const lifecycle = doc(db, 'organizations', 'org001', 'workspaceLifecycle', 'current');
  await assertSucceeds(getDoc(org));
  await assertFails(updateDoc(org, {status: 'archived', updatedAt: serverTimestamp()}));
  await assertFails(setDoc(lifecycle, {revision: 1}));
  await assertFails(getDoc(lifecycle));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'organizations', 'org001'), {
      status: 'archived', updatedAt: serverTimestamp(),
    });
  });
  await assertFails(getDoc(org));
  await assertFails(getDocs(collection(db, 'organizations', 'org001', 'products')));
});

// ============================================
// 3. TEST DOCUMENT BUILDERS
// ============================================

function profileData(uid, overrides = {}) {
  return {
    uid: uid,
    displayName: 'Test User',
    email: `${uid}@example.com`,
    photoUrl: null,
    phoneNumber: null,
    defaultOrganizationId: null,
    locale: 'en_IN',
    currency: 'INR',
    schemaVersion: 1,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function organizationData(ownerId, overrides = {}) {
  return {
    ownerId: ownerId,
    name: 'NEXU Test Business',
    legalName: null,
    businessType: 'retail',
    email: null,
    phone: null,
    address: null,
    gstin: null,
    currency: 'INR',
    country: 'IN',
    timezone: 'Asia/Kolkata',
    status: 'active',
    schemaVersion: 1,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function memberData(
  uid,
  orgId,
  role = 'owner',
  overrides = {},
) {
  return {
    userId: uid,
    organizationId: orgId,
    role: role,
    status: 'active',
    invitedBy: null,
    joinedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    schemaVersion: 1,
    ...overrides,
  };
}

function membershipReferenceData(uid, orgId) {
  return {
    userId: uid,
    organizationId: orgId,
    createdAt: serverTimestamp(),
  };
}

// ============================================
// 4. DATABASE SEEDING
// ============================================

async function seedProfile(uid, overrides = {}) {
  await testEnv.withSecurityRulesDisabled(
    async (context) => {
      const db = context.firestore();

      await setDoc(
        doc(db, 'users', uid),
        profileData(uid, overrides),
      );
    },
  );
}

async function seedOrganization(
  orgId = 'org001',
  ownerId = 'owner001',
  overrides = {},
) {
  await testEnv.withSecurityRulesDisabled(
    async (context) => {
      const db = context.firestore();

      const batch = writeBatch(db);

      batch.set(
        doc(db, 'organizations', orgId),
        organizationData(ownerId, overrides),
      );

      batch.set(
        doc(
          db,
          'organizations',
          orgId,
          'members',
          ownerId,
        ),
        memberData(ownerId, orgId),
      );

      batch.set(
        doc(db, 'users', ownerId),
        profileData(ownerId, {
          defaultOrganizationId: orgId,
        }),
      );

      batch.set(
        doc(
          db,
          'users',
          ownerId,
          'memberships',
          orgId,
        ),
        membershipReferenceData(ownerId, orgId),
      );

      await batch.commit();
    },
  );
}

async function seedMember(
  uid,
  orgId,
  role,
  status = 'active',
) {
  await testEnv.withSecurityRulesDisabled(
    async (context) => {
      const db = context.firestore();

      const batch = writeBatch(db);

      batch.set(
        doc(db, 'users', uid),
        profileData(uid),
      );

      batch.set(
        doc(
          db,
          'organizations',
          orgId,
          'members',
          uid,
        ),
        memberData(uid, orgId, role, {
          status: status,
        }),
      );

      batch.set(
        doc(
          db,
          'users',
          uid,
          'memberships',
          orgId,
        ),
        membershipReferenceData(uid, orgId),
      );

      await batch.commit();
    },
  );
}

// ============================================
// 5. WORKSPACE CREATION HELPER
// ============================================

function createWorkspaceBatch(
  db,
  uid,
  orgId,
  options = {},
) {
  const {
    includeMember = true,
    includeReference = true,
    updateDefault = true,
    role = 'owner',
    ownerId = uid,
  } = options;

  const batch = writeBatch(db);

  batch.set(
    doc(db, 'organizations', orgId),
    organizationData(ownerId),
  );

  if (includeMember) {
    batch.set(
      doc(
        db,
        'organizations',
        orgId,
        'members',
        uid,
      ),
      memberData(uid, orgId, role),
    );
  }

  if (includeReference) {
    batch.set(
      doc(
        db,
        'users',
        uid,
        'memberships',
        orgId,
      ),
      membershipReferenceData(uid, orgId),
    );
  }

  if (updateDefault) {
    batch.update(
      doc(db, 'users', uid),
      {
        defaultOrganizationId: orgId,
        updatedAt: serverTimestamp(),
      },
    );
  }

  return batch;
}

// ============================================
// 6. AUTHENTICATION TESTS
// ============================================

test('01 - Guest cannot read user profile', async () => {
  await seedProfile('user001');

  const db = guestUser();

  await assertFails(
    getDoc(doc(db, 'users', 'user001')),
  );
});

test('02 - Guest cannot create profile', async () => {
  const db = guestUser();

  await assertFails(
    setDoc(
      doc(db, 'users', 'user001'),
      profileData('user001'),
    ),
  );
});

test('03 - Unverified user cannot create profile', async () => {
  const db = unverifiedUser('user001');

  await assertFails(
    setDoc(
      doc(db, 'users', 'user001'),
      profileData('user001'),
    ),
  );
});

test('04 - Unverified user cannot read own profile', async () => {
  await seedProfile('user001');

  const db = unverifiedUser('user001');

  await assertFails(
    getDoc(doc(db, 'users', 'user001')),
  );
});

test('05 - Verified user can create own profile', async () => {
  const db = verifiedUser('user001');

  await assertSucceeds(
    setDoc(
      doc(db, 'users', 'user001'),
      profileData('user001'),
    ),
  );
});

// ============================================
// 7. PROFILE SECURITY TESTS
// ============================================

test('06 - User can read own profile', async () => {
  await seedProfile('user001');

  const db = verifiedUser('user001');

  await assertSucceeds(
    getDoc(doc(db, 'users', 'user001')),
  );
});

test('07 - User cannot read another profile', async () => {
  await seedProfile('user002');

  const db = verifiedUser('user001');

  await assertFails(
    getDoc(doc(db, 'users', 'user002')),
  );
});

test('08 - User cannot list all profiles', async () => {
  const db = verifiedUser('user001');

  await assertFails(
    getDocs(collection(db, 'users')),
  );
});

test('09 - User cannot create another profile', async () => {
  const db = verifiedUser('user001');

  await assertFails(
    setDoc(
      doc(db, 'users', 'user002'),
      profileData('user002'),
    ),
  );
});

test('10 - User can update display name', async () => {
  await seedProfile('user001');

  const db = verifiedUser('user001');

  await assertSucceeds(
    updateDoc(
      doc(db, 'users', 'user001'),
      {
        displayName: 'Updated Name',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('11 - User cannot change UID', async () => {
  await seedProfile('user001');

  const db = verifiedUser('user001');

  await assertFails(
    updateDoc(
      doc(db, 'users', 'user001'),
      {
        uid: 'user002',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('12 - User cannot insert unauthorized fields', async () => {
  const db = verifiedUser('user001');

  await assertFails(
    setDoc(
      doc(db, 'users', 'user001'),
      profileData('user001', {
        isSuperAdmin: true,
      }),
    ),
  );
});

test('13 - User cannot use a fake email', async () => {
  const db = verifiedUser('user001');

  await assertFails(
    setDoc(
      doc(db, 'users', 'user001'),
      profileData('user001', {
        email: 'fake@example.com',
      }),
    ),
  );
});

test('14 - User cannot delete own profile', async () => {
  await seedProfile('user001');

  const db = verifiedUser('user001');

  await assertFails(
    deleteDoc(doc(db, 'users', 'user001')),
  );
});

test('15 - User cannot change schema version', async () => {
  await seedProfile('user001');

  const db = verifiedUser('user001');

  await assertFails(
    updateDoc(
      doc(db, 'users', 'user001'),
      {
        schemaVersion: 99,
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

// ============================================
// 8. ATOMIC WORKSPACE CREATION TESTS
// ============================================

test('16 - Complete first workspace creation succeeds', async () => {
  await seedProfile('owner001');

  const db = verifiedUser('owner001');

  const batch = createWorkspaceBatch(
    db,
    'owner001',
    'org001',
  );

  await assertSucceeds(batch.commit());

  await assertSucceeds(
    getDoc(
      doc(db, 'organizations', 'org001'),
    ),
  );
});

test('17 - Workspace without owner membership fails', async () => {
  await seedProfile('owner001');

  const db = verifiedUser('owner001');

  const batch = createWorkspaceBatch(
    db,
    'owner001',
    'org001',
    {
      includeMember: false,
    },
  );

  await assertFails(batch.commit());
});

test('18 - Workspace without discovery reference fails', async () => {
  await seedProfile('owner001');

  const db = verifiedUser('owner001');

  const batch = createWorkspaceBatch(
    db,
    'owner001',
    'org001',
    {
      includeReference: false,
    },
  );

  await assertFails(batch.commit());
});

test('19 - First workspace without default selection fails', async () => {
  await seedProfile('owner001');

  const db = verifiedUser('owner001');

  const batch = createWorkspaceBatch(
    db,
    'owner001',
    'org001',
    {
      updateDefault: false,
    },
  );

  await assertFails(batch.commit());
});

test('20 - Workspace with incorrect owner ID fails', async () => {
  await seedProfile('owner001');

  const db = verifiedUser('owner001');

  const batch = createWorkspaceBatch(
    db,
    'owner001',
    'org001',
    {
      ownerId: 'anotherUser',
    },
  );

  await assertFails(batch.commit());
});

test('21 - Workspace with invalid initial role fails', async () => {
  await seedProfile('owner001');

  const db = verifiedUser('owner001');

  const batch = createWorkspaceBatch(
    db,
    'owner001',
    'org001',
    {
      role: 'admin',
    },
  );

  await assertFails(batch.commit());
});

test('22 - Second workspace preserves existing selection', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  const batch = createWorkspaceBatch(
    db,
    'owner001',
    'org002',
    {
      updateDefault: false,
    },
  );

  await assertSucceeds(batch.commit());

  const profile = await getDoc(
    doc(db, 'users', 'owner001'),
  );

  if (
    profile.data().defaultOrganizationId
    !== 'org001'
  ) {
    throw new Error(
      'Existing workspace selection was changed.',
    );
  }
});

test('23 - Second workspace cannot overwrite default during creation', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  const batch = createWorkspaceBatch(
    db,
    'owner001',
    'org002',
  );

  await assertFails(batch.commit());
});

// ============================================
// 9. ORGANIZATION ACCESS TESTS
// ============================================

test('24 - Owner can read own organization', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertSucceeds(
    getDoc(
      doc(db, 'organizations', 'org001'),
    ),
  );
});

test('25 - Outsider cannot read organization', async () => {
  await seedOrganization();

  const db = verifiedUser('outsider001');

  await assertFails(
    getDoc(
      doc(db, 'organizations', 'org001'),
    ),
  );
});

test('26 - Active employee can read organization', async () => {
  await seedOrganization();

  await seedMember(
    'employee001',
    'org001',
    'employee',
  );

  const db = verifiedUser('employee001');

  await assertSucceeds(
    getDoc(
      doc(db, 'organizations', 'org001'),
    ),
  );
});

test('27 - Suspended employee cannot read organization', async () => {
  await seedOrganization();

  await seedMember(
    'employee001',
    'org001',
    'employee',
    'suspended',
  );

  const db = verifiedUser('employee001');

  await assertFails(
    getDoc(
      doc(db, 'organizations', 'org001'),
    ),
  );
});

test('28 - Suspended organization blocks owner access', async () => {
  await seedOrganization(
    'org001',
    'owner001',
    {
      status: 'suspended',
    },
  );

  const db = verifiedUser('owner001');

  await assertFails(
    getDoc(
      doc(db, 'organizations', 'org001'),
    ),
  );
});

test('29 - Owner cannot access another organization', async () => {
  await seedOrganization('org001', 'owner001');

  await seedOrganization('org002', 'owner002');

  const db = verifiedUser('owner001');

  await assertFails(
    getDoc(
      doc(db, 'organizations', 'org002'),
    ),
  );
});

test('30 - User cannot list all organizations', async () => {
  const db = verifiedUser('owner001');

  await assertFails(
    getDocs(collection(db, 'organizations')),
  );
});

// ============================================
// 10. ROLE AND PRIVILEGE TESTS
// ============================================

test('31 - Owner can update business name', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertSucceeds(
    updateDoc(
      doc(db, 'organizations', 'org001'),
      {
        name: 'Updated Business',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('32 - Admin can update business name', async () => {
  await seedOrganization();

  await seedMember(
    'admin001',
    'org001',
    'admin',
  );

  const db = verifiedUser('admin001');

  await assertSucceeds(
    updateDoc(
      doc(db, 'organizations', 'org001'),
      {
        name: 'Updated by Admin',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('33 - Manager cannot update business name', async () => {
  await seedOrganization();

  await seedMember(
    'manager001',
    'org001',
    'manager',
  );

  const db = verifiedUser('manager001');

  await assertFails(
    updateDoc(
      doc(db, 'organizations', 'org001'),
      {
        name: 'Unauthorized Change',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('34 - Employee cannot promote himself', async () => {
  await seedOrganization();

  await seedMember(
    'employee001',
    'org001',
    'employee',
  );

  const db = verifiedUser('employee001');

  await assertFails(
    updateDoc(
      doc(
        db,
        'organizations',
        'org001',
        'members',
        'employee001',
      ),
      {
        role: 'owner',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('35 - Outsider cannot create fake owner membership', async () => {
  await seedOrganization();

  const db = verifiedUser('attacker001');

  await assertFails(
    setDoc(
      doc(
        db,
        'organizations',
        'org001',
        'members',
        'attacker001',
      ),
      memberData(
        'attacker001',
        'org001',
      ),
    ),
  );
});

test('36 - Admin cannot change owner ID', async () => {
  await seedOrganization();

  await seedMember(
    'admin001',
    'org001',
    'admin',
  );

  const db = verifiedUser('admin001');

  await assertFails(
    updateDoc(
      doc(db, 'organizations', 'org001'),
      {
        ownerId: 'admin001',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('37 - Owner cannot directly delete organization', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertFails(
    deleteDoc(
      doc(db, 'organizations', 'org001'),
    ),
  );
});

test('38 - Owner cannot directly change business currency', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertFails(
    updateDoc(
      doc(db, 'organizations', 'org001'),
      {
        currency: 'USD',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

// ============================================
// 11. MEMBERSHIP REFERENCE TESTS
// ============================================

test('39 - User can read own membership references', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertSucceeds(
    getDocs(
      collection(
        db,
        'users',
        'owner001',
        'memberships',
      ),
    ),
  );
});

test('40 - User cannot read another membership index', async () => {
  await seedOrganization();

  const db = verifiedUser('attacker001');

  await assertFails(
    getDocs(
      collection(
        db,
        'users',
        'owner001',
        'memberships',
      ),
    ),
  );
});

test('41 - Fake membership reference cannot grant access', async () => {
  await seedOrganization();

  await seedProfile('attacker001');

  const db = verifiedUser('attacker001');

  await assertFails(
    setDoc(
      doc(
        db,
        'users',
        'attacker001',
        'memberships',
        'org001',
      ),
      membershipReferenceData(
        'attacker001',
        'org001',
      ),
    ),
  );
});

test('42 - User cannot select unauthorized workspace', async () => {
  await seedOrganization();

  await seedProfile('attacker001');

  const db = verifiedUser('attacker001');

  await assertFails(
    updateDoc(
      doc(db, 'users', 'attacker001'),
      {
        defaultOrganizationId: 'org001',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('43 - Owner can clear default workspace', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertSucceeds(
    updateDoc(
      doc(db, 'users', 'owner001'),
      {
        defaultOrganizationId: null,
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

test('44 - Owner can select another owned workspace', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await createWorkspaceBatch(
    db,
    'owner001',
    'org002',
    {
      updateDefault: false,
    },
  ).commit();

  await assertSucceeds(
    updateDoc(
      doc(db, 'users', 'owner001'),
      {
        defaultOrganizationId: 'org002',
        updatedAt: serverTimestamp(),
      },
    ),
  );
});

// ============================================
// 12. SENSITIVE DATA PROTECTION
// ============================================

test('45 - Owner cannot directly create audit log', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertFails(
    setDoc(
      doc(
        db,
        'organizations',
        'org001',
        'audit_logs',
        'log001',
      ),
      {
        action: 'fake_action',
        createdAt: serverTimestamp(),
      },
    ),
  );
});

test('46 - User cannot activate paid subscription', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertFails(
    setDoc(
      doc(db, 'subscriptions', 'org001'),
      {
        plan: 'premium',
        status: 'active',
      },
    ),
  );
});

test('47 - Finance collection remains locked', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertFails(
    setDoc(
      doc(
        db,
        'organizations',
        'org001',
        'transactions',
        'txn001',
      ),
      {
        amountMinor: 100000,
        type: 'income',
      },
    ),
  );
});

test('48 - Inventory collection remains locked', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertFails(
    setDoc(
      doc(
        db,
        'organizations',
        'org001',
        'products',
        'product001',
      ),
      {
        name: 'Test Product',
        quantity: 100,
      },
    ),
  );
});

test('49 - Sales collection remains locked', async () => {
  await seedOrganization();

  const db = verifiedUser('owner001');

  await assertFails(
    setDoc(
      doc(
        db,
        'organizations',
        'org001',
        'sales',
        'sale001',
      ),
      {
        totalMinor: 500000,
      },
    ),
  );
});

test('50 - Unknown collections are denied', async () => {
  const db = verifiedUser('user001');

  await assertFails(
    setDoc(
      doc(db, 'unknown_collection', 'doc001'),
      {
        admin: true,
      },
    ),
  );
});

test('51 - Finance reads require verified finance role and active membership', async () => {
  await seedOrganization();
  await seedMember('admin001', 'org001', 'admin');
  await seedMember('employee001', 'org001', 'employee');
  for (const name of ['financialAccounts', 'financialTransactions', 'transactionCategories']) {
    const path = ['organizations', 'org001', name];
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), ...path, 'record'), {organizationId: 'org001'});
    });
    await assertSucceeds(getDocs(collection(verifiedUser('owner001'), ...path)));
    await assertSucceeds(getDocs(collection(verifiedUser('admin001'), ...path)));
    await assertFails(getDocs(collection(verifiedUser('employee001'), ...path)));
    await assertFails(getDocs(collection(verifiedUser('outsider'), ...path)));
    await assertFails(getDocs(collection(unverifiedUser('owner001'), ...path)));
    const owned = doc(verifiedUser('owner001'), ...path, 'record');
    await assertFails(updateDoc(owned, {currentBalanceMinor: 25}));
    await assertFails(deleteDoc(owned));
    await assertFails(setDoc(doc(verifiedUser('owner001'), ...path, 'new'), {}));
  }
  await assertFails(getDocs(collection(
    verifiedUser('owner001'), 'organizations', 'org001', 'financeAuditLogs',
  )));
  const journalClosure = ['organizations', 'org001', 'closedJournalAttempts', 'attempt'];
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), ...journalClosure), {createdBy: 'owner001'});
  });
  const closure = doc(verifiedUser('owner001'), ...journalClosure);
  await assertFails(getDoc(closure));
  await assertFails(updateDoc(closure, {createdBy: 'admin001'}));
  await assertFails(deleteDoc(closure));
});

test('52 - Customer reads require verified active membership', async () => {
  await seedOrganization();
  await seedOrganization('org002', 'otherOwner');
  for (const role of ['admin', 'manager', 'employee']) {
    await seedMember(role, 'org001', role);
  }
  await seedMember('inactive', 'org001', 'employee', 'suspended');
  const parts = ['organizations', 'org001', 'customers'];
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), ...parts, 'customer001'), {
      organizationId: 'org001', name: 'Test customer', version: 1,
    });
  });
  for (const uid of ['owner001', 'admin', 'manager', 'employee']) {
    const db = verifiedUser(uid);
    await assertSucceeds(getDocs(collection(db, ...parts)));
    await assertSucceeds(getDoc(doc(db, ...parts, 'customer001')));
    await assertFails(setDoc(doc(db, ...parts, 'new'), {name: 'New'}));
    await assertFails(updateDoc(doc(db, ...parts, 'customer001'), {version: 2}));
    await assertFails(deleteDoc(doc(db, ...parts, 'customer001')));
  }
  for (const db of [guestUser(), unverifiedUser('owner001'),
    verifiedUser('inactive'), verifiedUser('otherOwner')]) {
    await assertFails(getDocs(collection(db, ...parts)));
    await assertFails(getDoc(doc(db, ...parts, 'customer001')));
  }
  for (const name of ['customerAuditLogs', 'customerWriteLimits']) {
    const ref = doc(verifiedUser('owner001'), 'organizations', 'org001', name, 'x');
    await assertFails(getDoc(ref));
    await assertFails(setDoc(ref, {version: 1}));
  }
});

test('53 - Supplier reads require verified active membership', async () => {
  await seedOrganization();
  await seedOrganization('org002', 'otherOwner');
  for (const role of ['admin', 'manager', 'employee']) {
    await seedMember(role, 'org001', role);
  }
  await seedMember('inactive', 'org001', 'employee', 'suspended');
  const parts = ['organizations', 'org001', 'suppliers'];
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), ...parts, 'supplier001'), {
      organizationId: 'org001', name: 'Test supplier', version: 1,
    });
  });
  for (const uid of ['owner001', 'admin', 'manager']) {
    const db = verifiedUser(uid);
    await assertSucceeds(getDocs(collection(db, ...parts)));
    await assertSucceeds(getDoc(doc(db, ...parts, 'supplier001')));
    await assertFails(setDoc(doc(db, ...parts, 'new'), {name: 'New'}));
    await assertFails(updateDoc(doc(db, ...parts, 'supplier001'), {version: 2}));
    await assertFails(deleteDoc(doc(db, ...parts, 'supplier001')));
  }
  for (const db of [guestUser(), unverifiedUser('owner001'),
    verifiedUser('inactive'), verifiedUser('otherOwner'), verifiedUser('employee')]) {
    await assertFails(getDocs(collection(db, ...parts)));
    await assertFails(getDoc(doc(db, ...parts, 'supplier001')));
  }
  for (const name of ['supplierAuditLogs', 'supplierWriteLimits']) {
    const ref = doc(verifiedUser('owner001'), 'organizations', 'org001', name, 'x');
    await assertFails(getDoc(ref));
    await assertFails(setDoc(ref, {version: 1}));
  }
});

for (const name of ['products', 'categories', 'stock_movements', 'productCatalogue']) {
  test('Inventory access rules: ' + name, async () => {
    await seedOrganization();
    await seedOrganization('org002', 'otherOwner');
    for (const role of ['admin', 'manager', 'employee']) {
      await seedMember(role, 'org001', role);
    }
    await seedMember('inactive', 'org001', 'manager', 'suspended');
    const parts = ['organizations', 'org001', name];
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), ...parts, 'record'), {
        organizationId: 'org001', stockQuantity: 10, version: 1,
      });
    });
    const readers = name === 'products' ? ['owner001', 'admin'] :
      name === 'stock_movements' ? ['owner001', 'admin', 'manager'] :
        ['owner001', 'admin', 'manager', 'employee'];
    for (const uid of readers) {
      const db = verifiedUser(uid);
      await assertSucceeds(getDocs(collection(db, ...parts)));
      await assertSucceeds(getDoc(doc(db, ...parts, 'record')));
      await assertFails(setDoc(doc(db, ...parts, 'new'), {stockQuantity: 99}));
      await assertFails(updateDoc(doc(db, ...parts, 'record'), {stockQuantity: 99}));
      await assertFails(deleteDoc(doc(db, ...parts, 'record')));
    }
    for (const db of [guestUser(), unverifiedUser('owner001'),
      verifiedUser('inactive'), verifiedUser('otherOwner'),
      ...['manager', 'employee'].filter((uid) => !readers.includes(uid)).map(verifiedUser)]) {
      await assertFails(getDocs(collection(db, ...parts)));
      await assertFails(getDoc(doc(db, ...parts, 'record')));
      await assertFails(setDoc(doc(db, ...parts, 'new'), {stockQuantity: 99}));
    }
  });
}

test('Inventory internal collections are inaccessible to clients', async () => {
  await seedOrganization();
  for (const name of ['inventorySkuKeys', 'inventoryAuditLogs', 'inventoryWriteLimits']) {
    const parts = ['organizations', 'org001', name];
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), ...parts, 'record'), {version: 1});
    });
    const db = verifiedUser('owner001');
    await assertFails(getDocs(collection(db, ...parts)));
    await assertFails(getDoc(doc(db, ...parts, 'record')));
    await assertFails(setDoc(doc(db, ...parts, 'new'), {version: 1}));
    await assertFails(updateDoc(doc(db, ...parts, 'record'), {version: 2}));
    await assertFails(deleteDoc(doc(db, ...parts, 'record')));
  }
});

test('Workspace ownership offers are server-only', async () => {
  await seedOrganization();
  await seedMember('admin', 'org001', 'admin');
  const path = ['organizations', 'org001', 'ownershipTransfers', 'current'];
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), ...path), {
      from: 'owner001', to: 'admin', state: 'pending',
    });
  });
  for (const uid of ['owner001', 'admin']) {
    const offer = doc(verifiedUser(uid), ...path);
    await assertFails(getDoc(offer));
    await assertFails(updateDoc(offer, {state: 'accepted'}));
    await assertFails(deleteDoc(offer));
  }
});

test('Posting recovery and category budget documents are server-only', async () => {
  await seedOrganization();
  await seedMember('admin', 'org001', 'admin');
  const paths = [
    ['closedPurchaseReceipts', 'order-attempt'],
    ['closedPurchaseSettlements', 'payment-attempt'],
    ['closedSalesCollections', 'collection-attempt'],
    ['closedSaleReturns', 'return-attempt'],
    ['monthlyExpenseBudgets', '2026-12', 'categoryBudgets', 'materials'],
  ].map((parts) => ['organizations', 'org001', ...parts]);
  await testEnv.withSecurityRulesDisabled(async (context) => {
    for (const parts of paths) {
      await setDoc(doc(context.firestore(), ...parts), {organizationId: 'org001'});
    }
  });
  for (const uid of ['owner001', 'admin']) {
    const db = verifiedUser(uid);
    for (const parts of paths) {
      const record = doc(db, ...parts);
      await assertFails(getDoc(record));
      await assertFails(getDocs(collection(db, ...parts.slice(0, -1))));
      await assertFails(updateDoc(record, {amountMinor: 100}));
      await assertFails(deleteDoc(record));
    }
  }
});
