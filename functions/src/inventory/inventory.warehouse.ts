import {FieldValue, Transaction} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {financeActor} from "../finance/finance.operations";
import {validateId} from "../finance/finance.paths";
import {calculateStock} from "./inventory.balance";
import {catalogueProduct} from "./inventory.catalogue";
import {inventoryKey} from "./inventory.validation";

async function warehouseAccess(tx: Transaction, request: CallableRequest) {
  const uid = financeActor(request);
  const id = validateId(request.data?.organizationId);
  const org = db.collection("organizations").doc(id);
  const [o, m] = await tx.getAll(org, org.collection("members").doc(uid));
  const role = m.get("role");
  if (o.get("status") !== "active" || m.get("status") !== "active" ||
      m.get("organizationId") !== id || m.get("userId") !== uid ||
      !["owner", "admin", "manager"].includes(role) ||
      (role === "owner") !== (o.get("ownerId") === uid)) {
    throw new HttpsError("permission-denied", "Warehouse access denied.");
  }
  return {org, uid};
}

export async function warehouseCreate(request: CallableRequest) {
  const name = request.data?.name;
  if (typeof name !== "string" || !name.trim() || name.trim().length > 100 ||
      name.trim().toLowerCase() === "default") {
    throw new HttpsError("invalid-argument", "Invalid warehouse name.");
  }
  return db.runTransaction(async (tx) => {
    const {org, uid} = await warehouseAccess(tx, request);
    const id = inventoryKey(name.trim().toLowerCase());
    const ref = org.collection("warehouses").doc(id);
    if (!(await tx.get(ref)).exists) {
      tx.create(ref, {organizationId: org.id, name: name.trim(), createdBy: uid,
        createdAt: FieldValue.serverTimestamp()});
    }
    return {success: true, id};
  });
}

export async function warehouseBalances(request: CallableRequest) {
  const productId = validateId(request.data?.productId);
  return db.runTransaction(async (tx) => {
    const {org} = await warehouseAccess(tx, request);
    const product = await tx.get(org.collection("products").doc(productId));
    if (product.get("organizationId") !== org.id) {
      throw new HttpsError("not-found", "Product unavailable.");
    }
    const warehouses = await tx.get(
      org.collection("warehouses").orderBy("name"));
    const balances = product.get("warehouseBalances") ?? {};
    const locations = warehouses.docs.map((w) => ({
      id: w.id, name: w.get("name"), quantity: balances[w.id] ?? 0,
    }));
    return [{id: "default", name: "Default",
      quantity: product.get("stockQuantity")}, ...locations];
  }, {readOnly: true});
}

export async function warehouseTransfer(request: CallableRequest) {
  const data = request.data;
  const productId = validateId(data?.productId);
  const from = validateId(data.from);
  const to = validateId(data.to);
  const requestId = validateId(data.requestId);
  if (from === to || ![from, to].every((id) =>
    id === "default" || /^[0-9a-f]{64}$/.test(id)) ||
      !Number.isSafeInteger(data.quantity) || data.quantity <= 0) {
    throw new HttpsError("invalid-argument", "Invalid transfer.");
  }
  return db.runTransaction(async (tx) => {
    const {org, uid} = await warehouseAccess(tx, request);
    const id = inventoryKey(["warehouseTransfer", uid, requestId]);
    const fingerprint = inventoryKey([productId, from, to, data.quantity]);
    const movement = org.collection("stock_movements").doc(id);
    const product = org.collection("products").doc(productId);
    const [prior, p, ...locations] = await tx.getAll(movement, product,
      ...[from, to].filter((v) => v !== "default")
        .map((v) => org.collection("warehouses").doc(v)));
    if (prior.exists) {
      if (prior.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Transfer ID already used.");
      }
      return {success: true, id};
    }
    if (locations.some((l) => l.get("organizationId") !== org.id) ||
        p.get("organizationId") !== org.id || p.get("isArchived") !== false) {
      throw new HttpsError("failed-precondition", "Stock unavailable.");
    }
    const balances = {...p.get("warehouseBalances"),
      default: p.get("stockQuantity")};
    const sourceBefore = balances[from] ?? 0;
    const targetBefore = balances[to] ?? 0;
    balances[from] = calculateStock(sourceBefore, data.quantity, "stockOut");
    balances[to] = calculateStock(targetBefore, data.quantity, "stockIn");
    const {default: stockQuantity, ...warehouseBalances} = balances;
    for (const key of Object.keys(warehouseBalances)) {
      if (!warehouseBalances[key]) delete warehouseBalances[key];
    }
    const version = p.get("version") + 1;
    if (!Number.isSafeInteger(version) ||
        !Number.isSafeInteger(stockQuantity * p.get("purchasePriceMinor"))) {
      throw new HttpsError("failed-precondition", "Product limits exceeded.");
    }
    const now = FieldValue.serverTimestamp();
    tx.update(product, {stockQuantity, warehouseBalances, version,
      updatedAt: now});
    tx.set(org.collection("productCatalogue").doc(productId),
      catalogueProduct({...p.data(), stockQuantity, version}));
    tx.create(movement, {organizationId: org.id, productId, type: "transfer",
      from, to, quantity: data.quantity, balanceBefore: sourceBefore,
      balanceAfter: balances[from], destinationBalanceAfter: balances[to],
      fingerprint, reason: "Warehouse transfer",
      createdBy: uid, createdAt: now});
    return {success: true, id};
  });
}
