import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {inventoryKey} from "../inventory/inventory.validation";
import {calculateStock} from "../inventory/inventory.balance";
import {catalogueProduct} from "../inventory/inventory.catalogue";
import {returnEntitlement} from "./sales.returnTotals";

export async function returnSale(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "saleId",
        "productId", "requestId", "quantity", "reason"].includes(k)) ||
      !Number.isSafeInteger(d.quantity) || d.quantity <= 0 ||
      typeof d.reason !== "string" || !d.reason.trim() ||
      d.reason.trim().length > 500) {
    throw new HttpsError("invalid-argument", "Invalid return.");
  }
  const orgId = validateId(d.organizationId);
  const saleId = validateId(d.saleId);
  const productId = validateId(d.productId);
  const id = inventoryKey([uid, validateId(d.requestId)]);
  const fingerprint = inventoryKey([saleId, productId, d.quantity,
    d.reason.trim()]);
  const org = db.collection("organizations").doc(orgId);
  const sale = org.collection("sales").doc(saleId);
  const product = org.collection("products").doc(productId);
  const receipt = org.collection("saleReturns").doc(id);
  const tally = sale.collection("returnedLines").doc(productId);
  return db.runTransaction(async (tx) => {
    const [o, m, s, p, r, t] = await tx.getAll(org,
      org.collection("members").doc(uid), sale, product, receipt, tally);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Return denied.");
    }
    if (r.exists) {
      if (r.get("fingerprint") !== fingerprint) {
        throw new HttpsError("already-exists", "Request ID already used.");
      }
      return {success: true, id};
    }
    if (!s.exists || s.get("organizationId") !== orgId ||
        s.get("status") !== "completed" ||
        !["unposted", "posted", "notRequired"].includes(
          s.get("financeStatus")) ||
        s.get("paymentMethod") === "credit") {
      throw new HttpsError("failed-precondition", "Sale not eligible.");
    }
    const lines = s.get("schemaVersion") === 2 ? s.get("lines") : [s.data()];
    const line = Array.isArray(lines) ?
      lines.find((l) => l.productId === productId) : null;
    if (!line || !p.exists || p.get("organizationId") !== orgId ||
        p.get("isArchived") !== false || p.get("schemaVersion") !== 1) {
      throw new HttpsError("failed-precondition", "Product unavailable.");
    }
    const returned = t.exists ? t.get("quantity") : 0;
    const amountMinor = returnEntitlement(line.totalMinor, line.quantity,
      returned, d.quantity);
    const invoiceId = s.get("invoiceId");
    let creditNoteNumber: string | null = null;
    if (invoiceId != null) {
      const invoice = org.collection("invoices").doc(saleId);
      const issued = await tx.get(invoice);
      if (invoiceId !== saleId || issued.get("organizationId") !== orgId ||
          issued.get("saleId") !== saleId ||
          issued.get("status") !== "issued" ||
          typeof issued.get("invoiceNumber") !== "string") {
        throw new HttpsError("failed-precondition",
          "Issued invoice required.");
      }
      const count = (issued.get("creditNoteCount") ?? 0) + 1;
      const creditedMinor = (issued.get("creditedMinor") ?? 0) + amountMinor;
      if (!Number.isSafeInteger(count) ||
          !Number.isSafeInteger(creditedMinor) ||
          creditedMinor > issued.get("totalMinor")) {
        throw new HttpsError("failed-precondition", "Credit exceeds invoice.");
      }
      creditNoteNumber = "CN/" + issued.get("invoiceNumber") + "/" + count;
      tx.update(invoice, {creditNoteCount: count, creditedMinor});
      tx.create(invoice.collection("creditNotes").doc(id), {
        organizationId: orgId, invoiceId, saleId, returnId: id, productId,
        number: creditNoteNumber, quantity: d.quantity, amountMinor,
        currency: "INR", reason: d.reason.trim(), createdBy: uid,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
    const before = p.get("stockQuantity");
    const after = calculateStock(before, d.quantity, "stockIn");
    const version = p.get("version");
    if (!Number.isSafeInteger(version) || version < 1 ||
        version >= Number.MAX_SAFE_INTEGER ||
        !Number.isSafeInteger(after * p.get("purchasePriceMinor"))) {
      throw new HttpsError("failed-precondition", "Stock limits exceeded.");
    }
    const now = FieldValue.serverTimestamp();
    tx.set(tally, {quantity: returned + d.quantity});
    tx.update(sale, {hasReturns: true});
    tx.update(product, {stockQuantity: after, version: version + 1,
      updatedAt: now});
    tx.set(org.collection("productCatalogue").doc(productId),
      catalogueProduct({...p.data(), stockQuantity: after,
        version: version + 1}));
    tx.create(receipt, {organizationId: orgId, saleId, productId,
      ...(creditNoteNumber ? {invoiceId, creditNoteNumber} : {}),
      quantity: d.quantity, amountMinor, refundStatus: "pending",
      reason: d.reason.trim(), fingerprint, createdBy: uid, createdAt: now});
    tx.create(org.collection("stock_movements").doc("return_" + id),
      {organizationId: orgId, productId, type: "stockIn",
        quantity: d.quantity, balanceBefore: before, balanceAfter: after,
        reason: "Return " + id, createdBy: uid, createdAt: now});
    return {success: true, id};
  });
}
