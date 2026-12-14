import {calculateBalance} from "../finance/finance.balance";
import {FinancePaths, validateId} from "../finance/finance.paths";
import {DocumentSnapshot, FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {inventoryKey} from "../inventory/inventory.validation";
import {catalogueProduct} from "../inventory/inventory.catalogue";
import {calculateStock} from "../inventory/inventory.balance";
import {normalizeCart, cartTotals} from "./sales.cart";
import {saleTotals} from "./sales.totals";

function checkoutRole(o: DocumentSnapshot, m: DocumentSnapshot, uid: string) {
  const role = m.get("role");
  if (o.get("status") !== "active" || m.get("status") !== "active" ||
      m.get("userId") !== uid || m.get("organizationId") !== o.id ||
      !["owner", "admin", "manager", "employee"].includes(role) ||
      (role === "owner") !== (o.get("ownerId") === uid)) {
    throw new HttpsError("permission-denied", "Checkout denied.");
  }
  return role;
}

export async function resolveCheckout(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const org = db.collection("organizations")
    .doc(validateId(request.data?.organizationId));
  const id = inventoryKey([uid, validateId(request.data?.requestId)]);
  const closure = org.collection("closedCheckoutAttempts").doc(id);
  const limit = org.collection("salesWriteLimits").doc(uid);
  return db.runTransaction(async (tx) => {
    const [o, m, sale, closed, usage] = await tx.getAll(org,
      org.collection("members").doc(uid), org.collection("sales").doc(id),
      closure, limit);
    checkoutRole(o, m, uid);
    if (sale.exists) return {status: "recorded", id};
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
    return {status: "closed", id};
  });
}

export async function checkout(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  const keys = ["organizationId", "requestId", "lines", "customerId",
    "paymentMethod", "accountId"];
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !keys.includes(k)) ||
      !["cash", "upi", "bank", "credit"].includes(d.paymentMethod)) {
    throw new HttpsError("invalid-argument", "Invalid checkout.");
  }
  const orgId = validateId(d.organizationId);
  const requestId = validateId(d.requestId);
  const customerId = d.customerId == null ? null : validateId(d.customerId);
  if (d.paymentMethod === "credit" && !customerId) {
    throw new HttpsError("invalid-argument", "Credit requires a customer.");
  }
  const accountId = d.accountId == null ? null : validateId(d.accountId);
  if (accountId && d.paymentMethod === "credit") {
    throw new HttpsError("invalid-argument", "Credit cannot post cash income.");
  }
  const lines = normalizeCart(d.lines);
  const id = inventoryKey([uid, requestId]);
  const fingerprint = inventoryKey(["checkout", lines, customerId,
    d.paymentMethod, ...(accountId ? [accountId] : [])]);
  const org = db.collection("organizations").doc(orgId);
  const sale = org.collection("sales").doc(id);
  const limit = org.collection("salesWriteLimits").doc(uid);
  const refs = lines.map((l) => org.collection("products").doc(l.productId));
  return db.runTransaction(async (tx) => {
    const [o, m, prior, usage, closed] = await tx.getAll(
      org, org.collection("members").doc(uid), sale, limit,
      org.collection("closedCheckoutAttempts").doc(id));
    const role = checkoutRole(o, m, uid);
    if (role === "employee" && lines.some((l) => l.discountMinor !== 0)) {
      throw new HttpsError("permission-denied", "Checkout denied.");
    }
    if (closed.exists) {
      throw new HttpsError("failed-precondition", "Checkout attempt closed.");
    }
    if (prior.exists) {
      if (prior.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id};
    }
    if (customerId) {
      const c = await tx.get(org.collection("customers").doc(customerId));
      if (!c.exists || c.get("organizationId") !== orgId ||
          c.get("isArchived") !== false) {
        throw new HttpsError("failed-precondition", "Customer unavailable.");
      }
    }
    const products = await tx.getAll(...refs);
    const prepared = products.map((p, i) => {
      const l = lines[i];
      if (!p.exists || p.get("organizationId") !== orgId ||
          p.get("isArchived") !== false || p.get("schemaVersion") !== 1) {
        throw new HttpsError("failed-precondition", "Product unavailable.");
      }
      const before = p.get("stockQuantity");
      const after = calculateStock(before, l.quantity, "stockOut");
      const version = p.get("version");
      if (!Number.isSafeInteger(version) || version < 1 ||
          version >= Number.MAX_SAFE_INTEGER) {
        throw new HttpsError("failed-precondition", "Invalid version.");
      }
      const price = p.get("sellingPriceMinor");
      return {p, before, after, version, line: {...l,
        productName: p.get("name"), unitPriceMinor: price,
        ...saleTotals(l.quantity, price, l.discountMinor, l.taxBasisPoints)}};
    });
    const totals = cartTotals(prepared.map((p) => p.line));
    const quantity = lines.reduce((sum, l) => sum + l.quantity, 0);
    if (!Number.isSafeInteger(quantity)) {
      throw new HttpsError("invalid-argument", "Quantity exceeds limit.");
    }
    const window = Math.floor(Date.now() / 60000);
    const count = usage.get("window") === window ? usage.get("count") : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count >= 60) {
      throw new HttpsError("resource-exhausted", "Try again later.");
    }
    const account = accountId ?
      db.doc(FinancePaths.account(orgId, accountId)) : null;
    const financeId = "sales-" + inventoryKey(["sale", id]);
    const entry = db.doc(FinancePaths.transaction(orgId, financeId));
    let balance: number | undefined;
    if (account) {
      if (!["owner", "admin"].includes(role)) {
        throw new HttpsError("permission-denied", "Finance posting denied.");
      }
      const [a, e] = await tx.getAll(account, entry);
      const allowed = d.paymentMethod === "cash" ? ["cash"] :
        d.paymentMethod === "bank" ? ["bank"] : ["bank", "upi", "wallet"];
      if (e.exists || a.get("organizationId") !== orgId ||
          a.get("currency") !== "INR" || a.get("isArchived") !== false ||
          !allowed.includes(a.get("type"))) {
        throw new HttpsError("failed-precondition",
          "Payment account unavailable.");
      }
      if (totals.totalMinor > 0) {
        balance = calculateBalance({type: "income",
          amountMinor: totals.totalMinor,
          sourceBalanceMinor: a.get("currentBalanceMinor")}).sourceBalanceMinor;
      }
    }
    const now = FieldValue.serverTimestamp();
    if (account && balance !== undefined) {
      tx.update(account, {currentBalanceMinor: balance, updatedAt: now});
      tx.create(entry, {organizationId: orgId, accountId,
        destinationAccountId: null, categoryId: null, type: "income",
        amountMinor: totals.totalMinor, currency: "INR", title: "Sales receipt",
        description: null, referenceNumber: null, transactionDate: now,
        status: "completed", sourceModule: "sales", sourceId: id,
        createdBy: uid, createdAt: now, updatedAt: now});
    }
    tx.create(sale, {organizationId: orgId, customerId,
      productName: prepared.map((p) => p.line.productName).join(", "),
      quantity, lines: prepared.map((p) => p.line), ...totals,
      paymentMethod: d.paymentMethod, status: "completed",
      financeStatus: totals.totalMinor === 0 && d.paymentMethod !== "credit" ?
        "notRequired" : balance !== undefined ? "posted" : "unposted",
      ...(balance !== undefined ? {financeTransactionId: financeId,
        financeAccountId: accountId, financePostedBy: uid,
        financePostedAt: now} : {}),
      ...(d.paymentMethod === "credit" ? {
        receivableStatus: totals.totalMinor === 0 ? "settled" : "outstanding",
        receivableOriginalMinor: totals.totalMinor,
        receivableOutstandingMinor: totals.totalMinor,
        receivablePaidMinor: 0,
      } : {}),
      fingerprint, createdBy: uid,
      createdAt: now, schemaVersion: 2});
    for (const item of prepared) {
      const productId = item.line.productId;
      tx.update(item.p.ref, {stockQuantity: item.after,
        version: item.version + 1, updatedAt: now});
      tx.set(org.collection("productCatalogue").doc(productId),
        catalogueProduct({...item.p.data(), stockQuantity: item.after,
          version: item.version + 1}));
      tx.create(org.collection("stock_movements").doc(
        inventoryKey(["checkout", id, productId])),
      {organizationId: orgId, productId, type: "stockOut",
        quantity: item.line.quantity, balanceBefore: item.before,
        balanceAfter: item.after, reason: "Sale " + id,
        createdBy: uid, createdAt: now});
    }
    tx.set(limit, {window, count: count + 1});
    return {success: true, id};
  });
}
