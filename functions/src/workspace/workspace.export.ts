import {
  CollectionReference, DocumentSnapshot, FieldPath, Query,
  QueryDocumentSnapshot, Timestamp, Transaction,
} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {financeActor} from "../finance/finance.operations";
import {validateId} from "../finance/finance.paths";

const collections = new Map<string, readonly string[]>([
  ["directory", ["customers", "suppliers"]],
  ["inventory", ["products", "categories", "warehouses", "stock_movements"]],
  ["commerce", ["sales", "saleReturns", "purchases", "purchaseReturns",
    "invoices", "outwardGstDocuments"]],
  ["finance", ["financialAccounts", "financialTransactions",
    "transactionCategories", "monthlyExpenseBudgets", "journals",
    "journalBalances"]],
  ["workforce", ["employees"]],
]);

const children = new Map<string, readonly string[]>([
  ["invoices", ["creditNotes", "commercialCorrections"]],
  ["monthlyExpenseBudgets", ["categoryBudgets"]],
  ["employees", ["attendance", "payroll"]],
]);

type ExportRecord = {id: string; parentId?: string; data: unknown};
type ExportCursor = {
  index: number; parent: string | null; after: string | null;
};
type ExportCollection = {root: string; nested?: string};

function requireOwner(
  organization: DocumentSnapshot, member: DocumentSnapshot, uid: string
) {
  if (organization.get("status") !== "active" ||
      organization.get("ownerId") !== uid ||
      member.get("userId") !== uid ||
      member.get("organizationId") !== organization.id ||
      member.get("status") !== "active" || member.get("role") !== "owner") {
    throw new HttpsError("permission-denied",
      "Workspace export requires the active owner.");
  }
}

function exportRecord(doc: DocumentSnapshot, organizationId: string,
  parentId?: string): ExportRecord {
  const data = doc.data();
  if (!data || (data.organizationId != null &&
      data.organizationId !== organizationId)) {
    throw new HttpsError("failed-precondition",
      "This section contains a record with an invalid workspace.");
  }
  if (parentId && (doc.ref.parent.id === "creditNotes" ||
      doc.ref.parent.id === "commercialCorrections") &&
      data.invoiceId != null && data.invoiceId !== parentId) {
    throw new HttpsError("failed-precondition",
      "The invoice contains a record with an invalid invoice link.");
  }
  return {id: doc.id, ...(parentId ? {parentId} : {}), data};
}

async function exportPage(tx: Transaction, org: DocumentSnapshot,
  steps: ExportCollection[], cursor: ExportCursor) {
  const records: Record<string, ExportRecord[]> = {};
  let bytes = 0;
  let count = 0;
  let remainingQueries = 40;

  while (cursor.index < steps.length && count < 100 && remainingQueries > 0) {
    const {root, nested} = steps[cursor.index];
    const roots = org.ref.collection(root);
    const parent = cursor.parent;
    if (nested && parent === null) {
      const first = await tx.get(
        roots.orderBy(FieldPath.documentId()).limit(1));
      remainingQueries--;
      if (first.empty) cursor.index++;
      else cursor.parent = first.docs[0].id;
      continue;
    }
    const parentRef = nested && parent !== null ? roots.doc(parent) : null;
    if (parentRef) {
      exportRecord(await tx.get(parentRef), org.id);
      remainingQueries--;
    }
    const collection = nested && parentRef ?
      parentRef.collection(nested) : roots;
    const base = collection.orderBy(FieldPath.documentId());
    const query = cursor.after === null ? base : base.startAfter(cursor.after);
    const limit = Math.min(20, 100 - count);
    const page = await tx.get(query.limit(limit));
    remainingQueries--;
    for (const doc of page.docs) {
      const item = exportRecord(doc, org.id, parentRef?.id);
      const size = Buffer.byteLength(JSON.stringify(item), "utf8");
      if (size > 2 * 1024 * 1024) {
        throw new HttpsError("resource-exhausted",
          "A single record exceeds the export limit.");
      }
      if (bytes + size > 2 * 1024 * 1024) return {records, next: cursor};
      (records[collection.id] ??= []).push(item);
      bytes += size;
      count++;
      cursor.after = doc.id;
    }
    if (page.size === limit) continue;
    if (parentRef) {
      const next = await tx.get(roots.orderBy(FieldPath.documentId())
        .startAfter(parentRef.id).limit(1));
      remainingQueries--;
      cursor.parent = next.docs[0]?.id ?? null;
      if (!next.empty) {
        cursor.after = null;
        continue;
      }
    }
    cursor.index++;
    cursor.after = null;
  }
  return {records, next: cursor.index < steps.length ? cursor : null};
}

async function exportWorkspacePage(
  organizationId: string, uid: string, section: string,
  paths: readonly string[],
  continuation: unknown
) {
  const steps: ExportCollection[] = paths.flatMap((root) => [
    {root}, ...(children.get(root) ?? []).map((nested) => ({root, nested})),
  ]);
  const cursor: ExportCursor = {index: 0, parent: null, after: null};
  let readTime: Timestamp | undefined;
  if (continuation !== undefined) {
    const input = continuation as Record<string, unknown> | null;
    const {index, parent, after, snapshot, organization, exportSection} =
      input ?? {};
    if (organization !== organizationId || exportSection !== section ||
        typeof index !== "number" || !Number.isInteger(index) ||
        index < 0 || index >= steps.length ||
        (!steps[index].nested && parent !== null) ||
        (steps[index].nested && parent === null && after !== null) ||
        !Array.isArray(snapshot) || snapshot.length !== 2 ||
        snapshot.some((part) => !Number.isSafeInteger(part)) ||
        snapshot[1] < 0 || snapshot[1] >= 1e9 ||
        snapshot[0] > Math.floor(Date.now() / 1000) + 5 ||
        snapshot[0] < Math.floor(Date.now() / 1000) - 50 * 60) {
      throw new HttpsError("invalid-argument",
        "The export expired or its continuation is invalid.");
    }
    cursor.index = index;
    cursor.parent = parent === null ? null : validateId(parent);
    cursor.after = after === null ? null : validateId(after);
    readTime = new Timestamp(snapshot[0], snapshot[1]);
  }
  const org = db.collection("organizations").doc(organizationId);
  const member = org.collection("members").doc(uid);
  if (readTime) {
    // Recheck current access before reading any historical records.
    const [currentOrg, currentMember] = await db.getAll(org, member);
    requireOwner(currentOrg, currentMember, uid);
  }
  return db.runTransaction(async (tx) => {
    const [organization, membership] = await tx.getAll(org, member);
    requireOwner(organization, membership, uid);
    const timestamp = readTime ?? organization.readTime;
    const {records, next} = await exportPage(tx, organization, steps, cursor);
    return {
      exportedAt: timestamp.toDate().toISOString(),
      json: JSON.stringify(records),
      ...(continuation === undefined ? {collections: steps.map((step) =>
        step.nested ?? step.root)} : {}),
      next: next && {...next,
        organization: organizationId, exportSection: section,
        snapshot: [timestamp.seconds, timestamp.nanoseconds]},
    };
  }, {readOnly: true, ...(readTime ? {readTime} : {})});
}

export async function exportWorkspace(request: CallableRequest) {
  const uid = financeActor(request);
  const organizationId = validateId(request.data?.organizationId);
  const section = request.data?.section;
  const paths = typeof section === "string" ? collections.get(section) : null;
  if (!paths) {
    throw new HttpsError("invalid-argument", "Choose a data section.");
  }
  if (request.data?.paged === true) {
    return exportWorkspacePage(organizationId, uid, section, paths,
      request.data.continuation);
  }
  const org = db.collection("organizations").doc(organizationId);
  return db.runTransaction(async (tx) => {
    const [organization, member] = await tx.getAll(
      org, org.collection("members").doc(uid)
    );
    requireOwner(organization, member, uid);

    const records: Record<string, ExportRecord[]> = {};
    let count = 0;
    let bytes = 0;
    async function appendCollection(
      collection: CollectionReference, parent?: QueryDocumentSnapshot
    ) {
      const base = collection.orderBy(FieldPath.documentId());
      const items = records[collection.id] ??= [];
      let after: string | null = null;
      do {
        const query: Query = after === null ? base : base.startAfter(after);
        const page = await tx.get(query.limit(10));
        for (const doc of page.docs) {
          const item = exportRecord(doc, organizationId, parent?.id);
          bytes += Buffer.byteLength(JSON.stringify(item), "utf8");
          count++;
          if (count > 1000 || bytes > 2 * 1024 * 1024) {
            throw new HttpsError("resource-exhausted",
              "This section exceeds the download limit.");
          }
          items.push(item);
        }
        const nestedCollections = children.get(collection.id) ?? [];
        await Promise.all(page.docs.flatMap((doc) =>
          nestedCollections.map((nested) =>
            appendCollection(doc.ref.collection(nested), doc))));
        after = page.size === 10 ? page.docs[9].id : null;
      } while (after !== null);
    }
    for (const collection of paths) {
      records[collection] = [];
      const nestedCollections = children.get(collection) ?? [];
      for (const nested of nestedCollections) records[nested] = [];
      await appendCollection(org.collection(collection));
      for (const nested of nestedCollections) {
        records[nested].sort((left, right) =>
          (left.parentId ?? "").localeCompare(right.parentId ?? "") ||
          left.id.localeCompare(right.id));
      }
    }
    return {
      json: JSON.stringify({
        schemaVersion: 1, organizationId, section,
        exportedAt: new Date().toISOString(), records,
      }),
    };
  }, {readOnly: true});
}
