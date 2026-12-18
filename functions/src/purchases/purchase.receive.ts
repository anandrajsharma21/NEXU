import {DocumentSnapshot, FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {FinancePaths, validateId} from "../finance/finance.paths";
import {calculateBalance} from "../finance/finance.balance";
import {inventoryKey} from "../inventory/inventory.validation";
import {catalogueProduct} from "../inventory/inventory.catalogue";
import {calculateStock} from "../inventory/inventory.balance";
import {cartTotals} from "../sales/sales.cart";
import {purchaseLines} from "./purchase.totals";
import {isSupplierBillDate, supplierBillKey} from "./purchase.bill";

function assertPurchaseAccess(
  orgId: string, uid: string, org: DocumentSnapshot, member: DocumentSnapshot,
  needsFinance: boolean
) {
  const role = member.get("role");
  if (org.get("status") !== "active" || member.get("status") !== "active" ||
      member.get("organizationId") !== orgId || member.get("userId") !== uid ||
      !["owner", "admin", "manager"].includes(role) ||
      (role === "owner") !== (org.get("ownerId") === uid) ||
      (needsFinance && role === "manager")) {
    throw new HttpsError("permission-denied", "Purchase denied.");
  }
}

export async function receivePurchase(request: CallableRequest) {
  return recordPurchase(request, false);
}

export async function resolvePurchaseReceipt(request: CallableRequest) {
  return resolvePurchaseAttempt(request, false);
}

export async function resolvePurchaseOrder(request: CallableRequest) {
  return resolvePurchaseAttempt(request, true);
}

function purchaseId(uid: string, requestId: string, ordering: boolean) {
  return (ordering ? "order-" : "") + inventoryKey([uid, requestId]);
}

async function resolvePurchaseAttempt(
  request: CallableRequest, ordering: boolean
) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const orgId = validateId(request.data?.organizationId);
  const id = purchaseId(uid, validateId(request.data?.requestId), ordering);
  const org = db.collection("organizations").doc(orgId);
  const purchase = org.collection("purchases").doc(id);
  const closure = org.collection("closedPurchaseReceipts").doc(id);
  const limit = org.collection("purchaseWriteLimits").doc(uid);
  return db.runTransaction(async (tx) => {
    const [o, m, receipt, closed, usage] = await tx.getAll(
      org, org.collection("members").doc(uid), purchase, closure, limit);
    assertPurchaseAccess(orgId, uid, o, m, ordering);
    if (receipt.exists) {
      if (receipt.get("createdBy") !== uid ||
          receipt.get("organizationId") !== orgId) {
        throw new HttpsError("permission-denied", "Purchase unavailable.");
      }
      return {status: "recorded"};
    }
    if (!closed.exists) {
      const window = Math.floor(Date.now() / 60000);
      const count = usage.get("window") === window ? usage.get("count") : 0;
      if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
        throw new HttpsError("resource-exhausted", "Try again later.");
      }
      tx.create(closure, {createdBy: uid,
        createdAt: FieldValue.serverTimestamp()});
      tx.set(limit, {window, count: count + 1});
    }
    return {status: "closed"};
  });
}

export async function createPurchaseOrder(request: CallableRequest) {
  return recordPurchase(request, true);
}

export async function cancelPurchaseOrder(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const orgId = validateId(request.data?.organizationId);
  const id = validateId(request.data?.orderId);
  const org = db.collection("organizations").doc(orgId);
  const order = org.collection("purchases").doc(id);
  return db.runTransaction(async (tx) => {
    const [o, m, existing] = await tx.getAll(org,
      org.collection("members").doc(uid), order);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("organizationId") !== orgId || m.get("userId") !== uid ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Order access denied.");
    }
    if (!existing.exists || existing.get("organizationId") !== orgId ||
        !["ordered", "cancelled"].includes(existing.get("status"))) {
      throw new HttpsError("failed-precondition", "Order unavailable.");
    }
    if (existing.get("status") === "ordered") {
      tx.update(order, {status: "cancelled", cancelledBy: uid,
        cancelledAt: FieldValue.serverTimestamp()});
    }
    return {success: true, id};
  });
}

async function recordPurchase(request: CallableRequest, ordering: boolean) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "requestId",
        "supplierId", "lines", "accountId", "reference", "orderId", "billDate"]
        .includes(k))) {
    throw new HttpsError("invalid-argument", "Invalid purchase.");
  }
  const orgId = validateId(d.organizationId);
  const supplierId = validateId(d.supplierId);
  const requestId = validateId(d.requestId);
  const accountId = d.accountId == null ? null : validateId(d.accountId);
  const orderId = d.orderId == null ? null : validateId(d.orderId);
  if (ordering && (accountId || orderId)) {
    throw new HttpsError("invalid-argument", "Invalid order details.");
  }
  const billDate = d.billDate;
  if (billDate !== undefined && (ordering || !isSupplierBillDate(billDate))) {
    throw new HttpsError("invalid-argument", "Invalid supplier bill date.");
  }
  if (typeof d.reference !== "string" || !d.reference.trim() ||
      d.reference.trim().length > 200) {
    throw new HttpsError("invalid-argument", "Supplier reference required.");
  }
  const lines = purchaseLines(d.lines);
  const totals = cartTotals(lines);
  const id = purchaseId(uid, requestId, ordering);
  const fingerprint = inventoryKey([supplierId, lines, accountId,
    d.reference.trim(), ...(orderId ? [orderId] : []),
    ...(billDate ? [{billDate}] : [])]);
  const org = db.collection("organizations").doc(orgId);
  const purchase = org.collection("purchases").doc(id);
  const supplier = org.collection("suppliers").doc(supplierId);
  const billKey = supplierBillKey(supplierId, d.reference);
  const bill = org.collection("purchaseBillKeys").doc(billKey);
  const rate = org.collection("purchaseWriteLimits").doc(uid);
  const account = accountId ?
    db.doc(FinancePaths.account(orgId, accountId)) : null;
  const entry = db.doc(FinancePaths.transaction(orgId, "purchase-" + id));
  return db.runTransaction(async (tx) => {
    const [o, m, prior, s, usage, existingBill] = await tx.getAll(org,
      org.collection("members").doc(uid), purchase, supplier, rate, bill);
    assertPurchaseAccess(orgId, uid, o, m,
      Boolean(account || ordering || orderId));
    if ((await tx.get(org.collection("closedPurchaseReceipts")
      .doc(id))).exists) {
      throw new HttpsError("failed-precondition",
        ordering ? "Order attempt closed." : "Receipt attempt closed.");
    }
    if (prior.exists) {
      if (prior.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id};
    }
    if (!ordering && existingBill.exists) {
      throw new HttpsError("already-exists", "Supplier bill already recorded.");
    }
    if (!s.exists || s.get("organizationId") !== orgId ||
        s.get("isArchived") !== false) {
      throw new HttpsError("failed-precondition", "Supplier unavailable.");
    }
    const window = Math.floor(Date.now() / 60000);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
      throw new HttpsError("resource-exhausted", "Try again later.");
    }
    const products = await tx.getAll(...lines.map((l) =>
      org.collection("products").doc(l.productId)));
    if (ordering) {
      if (products.some((product) =>
        !product.exists || product.get("organizationId") !== orgId ||
        product.get("isArchived") !== false)) {
        throw new HttpsError("failed-precondition", "Product unavailable.");
      }
      tx.create(purchase, {organizationId: orgId, supplierId, lines,
        ...totals, reference: d.reference.trim(), fingerprint,
        orderLineKey: inventoryKey(lines),
        status: "ordered", createdBy: uid, schemaVersion: 1,
        createdAt: FieldValue.serverTimestamp()});
      tx.set(rate, {window, count: count + 1});
      return {success: true, id};
    }
    const orderRef = orderId ? org.collection("purchases").doc(orderId) : null;
    if (orderRef) {
      const order = await tx.get(orderRef);
      if (order.get("status") !== "ordered" ||
          order.get("organizationId") !== orgId ||
          order.get("supplierId") !== supplierId ||
          order.get("orderLineKey") !== inventoryKey(lines)) {
        throw new HttpsError("failed-precondition", "Order no longer matches.");
      }
    }
    const prepared = products.map((p, i) => {
      const l = lines[i];
      const version = p.get("version");
      if (!p.exists || p.get("organizationId") !== orgId ||
          p.get("isArchived") !== false || p.get("schemaVersion") !== 1 ||
          !Number.isSafeInteger(version) || version < 1 ||
          version >= Number.MAX_SAFE_INTEGER) {
        throw new HttpsError("failed-precondition", "Product unavailable.");
      }
      const before = p.get("stockQuantity");
      const after = calculateStock(before, l.quantity, "stockIn");
      if (!Number.isSafeInteger(after * p.get("purchasePriceMinor"))) {
        throw new HttpsError("failed-precondition", "Stock value too large.");
      }
      return {p, l, before, after, version};
    });
    let balance: number | undefined;
    if (account) {
      const [a, e] = await tx.getAll(account, entry);
      if (e.exists || a.get("organizationId") !== orgId ||
          a.get("currency") !== "INR" || a.get("isArchived") !== false ||
          !["cash", "bank", "upi", "wallet"].includes(a.get("type"))) {
        throw new HttpsError("failed-precondition", "Account unavailable.");
      }
      if (totals.totalMinor > 0) {
        balance = calculateBalance({type: "expense",
          amountMinor: totals.totalMinor,
          sourceBalanceMinor: a.get("currentBalanceMinor")}).sourceBalanceMinor;
      }
    }
    const now = FieldValue.serverTimestamp();
    const paid = balance !== undefined ? totals.totalMinor : 0;
    tx.create(bill, {purchaseId: id, supplierId, createdAt: now});
    if (orderRef) tx.update(orderRef, {status: "fulfilled", receiptId: id});
    tx.create(purchase, {organizationId: orgId, supplierId,
      ...(orderId ? {orderId} : {}),
      ...(billDate ? {billDate} : {}),
      reference: d.reference.trim(), lines, ...totals, fingerprint,
      status: "received", paidMinor: paid,
      outstandingMinor: totals.totalMinor - paid,
      financeStatus: totals.totalMinor === 0 ? "notRequired" :
        balance !== undefined ? "posted" : "unposted",
      createdBy: uid, createdAt: now, schemaVersion: 1});
    tx.set(org.collection("purchaseCatalogue").doc(id), {
      organizationId: orgId, supplierId, reference: d.reference.trim(),
      status: "received", createdAt: now,
      lines: lines.map((l) => ({productId: l.productId, quantity: l.quantity})),
    });
    if (account && balance !== undefined) {
      tx.update(account, {currentBalanceMinor: balance, updatedAt: now});
      tx.create(entry, {organizationId: orgId, accountId,
        destinationAccountId: null, categoryId: null, type: "expense",
        amountMinor: paid, currency: "INR", title: "Purchase payment",
        description: null, referenceNumber: d.reference.trim(),
        transactionDate: now, status: "completed", sourceModule: "purchases",
        sourceId: id, createdBy: uid, createdAt: now, updatedAt: now});
    }
    for (const item of prepared) {
      tx.update(item.p.ref, {stockQuantity: item.after,
        version: item.version + 1, updatedAt: now});
      tx.set(org.collection("productCatalogue").doc(item.l.productId),
        catalogueProduct({...item.p.data(), stockQuantity: item.after,
          version: item.version + 1}));
      tx.create(org.collection("stock_movements").doc(
        inventoryKey(["purchase", id, item.l.productId])), {
        organizationId: orgId, productId: item.l.productId, type: "stockIn",
        quantity: item.l.quantity, balanceBefore: item.before,
        balanceAfter: item.after, reason: "Purchase " + id,
        createdBy: uid, createdAt: now});
    }
    tx.set(rate, {window, count: count + 1});
    return {success: true, id};
  });
}
