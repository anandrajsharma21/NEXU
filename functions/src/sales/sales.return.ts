import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {financeActor, runOperation} from "../finance/finance.operations";
import {inventoryKey} from "../inventory/inventory.validation";
import {calculateStock} from "../inventory/inventory.balance";
import {catalogueProduct} from "../inventory/inventory.catalogue";
import {returnEntitlement} from "./sales.returnTotals";
import {creditGstLine} from "../invoices/invoice.gst";
import {creditSaleBalance} from "./sales.creditBalance";

export async function resolveSaleReturn(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const id = inventoryKey([uid, validateId(request.data?.requestId)]);
  const org = db.collection("organizations").doc(orgId);
  const result = await runOperation(
    uid, orgId, "resolveSaleReturn", id, id, async (tx) => {
      const saved = await tx.get(org.collection("saleReturns").doc(id));
      if (saved.exists) {
        if (saved.get("organizationId") !== orgId ||
            saved.get("createdBy") !== uid) {
          throw new HttpsError("permission-denied", "Return unavailable.");
        }
        return "recorded";
      }
      tx.create(org.collection("closedSaleReturns").doc(id), {
        createdBy: uid, createdAt: FieldValue.serverTimestamp(),
      });
      return "closed";
    });
  return {status: result.id};
}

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
  const closure = org.collection("closedSaleReturns").doc(id);
  const tally = sale.collection("returnedLines").doc(productId);
  return db.runTransaction(async (tx) => {
    const [o, m, s, p, r, t, closed] = await tx.getAll(org,
      org.collection("members").doc(uid), sale, product, receipt, tally,
      closure);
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
    if (closed.exists) {
      throw new HttpsError("failed-precondition", "Return attempt closed.");
    }
    const credit = s.get("paymentMethod") === "credit";
    const status = s.get("financeStatus");
    if (!s.exists || s.get("organizationId") !== orgId ||
        s.get("status") !== "completed" ||
        !(["unposted", "posted", "notRequired"].includes(status) ||
          (credit && status === "partiallyPosted"))) {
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
    const balance = credit ? creditSaleBalance(s.data()!) : null;
    if (credit &&
        (!balance || amountMinor > balance.total - balance.returned)) {
      throw new HttpsError("failed-precondition", "Invalid credit balance.");
    }
    const appliedMinor = balance ? Math.min(amountMinor, balance.due) : 0;
    const refundMinor = amountMinor - appliedMinor;
    const remaining = balance ? balance.due - appliedMinor : 0;
    const invoiceId = s.get("invoiceId");
    let creditNoteNumber: string | null = null;
    if (invoiceId != null) {
      const invoice = org.collection("invoices").doc(validateId(invoiceId));
      const issued = await tx.get(invoice);
      if (issued.get("organizationId") !== orgId ||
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
      const gst = issued.get("gst");
      const creditTax = gst ? creditGstLine(gst, productId, line.quantity,
        returned, d.quantity, amountMinor) : null;
      if (creditTax) {
        const local = new Date(Date.now() + 330 * 60000);
        const year = local.getUTCFullYear() - (local.getUTCMonth() < 3 ? 1 : 0);
        const series = org.collection("invoiceCounters").doc("credit-" + year);
        const counter = await tx.get(series);
        const previous = counter.exists ? counter.get("lastNumber") : 0;
        if (!Number.isSafeInteger(previous) || previous < 0 ||
            previous >= 99999999) {
          throw new HttpsError("failed-precondition", "Credit series full.");
        }
        creditNoteNumber = "CN/" + year + "/" + String(previous + 1)
          .padStart(8, "0");
        tx.set(series, {lastNumber: previous + 1});
        tx.create(org.collection("outwardGstDocuments").doc("C-" + id), {
          organizationId: orgId, type: "Credit note", number: creditNoteNumber,
          originalNumber: issued.get("invoiceNumber"),
          date: FieldValue.serverTimestamp(), sellerGstin: gst.sellerGstin,
          buyerGstin: gst.buyerGstin, buyerName: gst.buyerName ?? null,
          stateCode: gst.stateCode,
          localTax: gst.localTax, lines: [{...creditTax, quantity: d.quantity,
            totalMinor: amountMinor}],
        });
      } else {
        creditNoteNumber = "CN/" + issued.get("invoiceNumber") + "/" + count;
      }
      tx.update(invoice, {creditNoteCount: count, creditedMinor});
      tx.create(invoice.collection("creditNotes").doc(id), {
        organizationId: orgId, invoiceId, saleId, returnId: id, productId,
        number: creditNoteNumber, quantity: d.quantity, amountMinor,
        currency: "INR", reason: d.reason.trim(), createdBy: uid,
        ...(creditTax ? {gst: creditTax} : {}),
        productName: line.productName ?? productId,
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
    tx.update(sale, {hasReturns: true, ...(balance ? {
      receivableOriginalMinor: balance.total,
      receivableReturnedMinor: balance.returned + amountMinor,
      receivableRefundMinor: balance.refunds + refundMinor,
      receivableOutstandingMinor: remaining,
      receivableStatus: remaining === 0 ? "settled" :
        balance.paid > 0 ? "partial" : "outstanding",
      financeStatus: remaining === 0 ? "posted" :
        balance.paid > 0 ? "partiallyPosted" : "unposted",
      updatedAt: now,
    } : {})});
    tx.update(product, {stockQuantity: after, version: version + 1,
      updatedAt: now});
    tx.set(org.collection("productCatalogue").doc(productId),
      catalogueProduct({...p.data(), stockQuantity: after,
        version: version + 1}));
    tx.create(receipt, {organizationId: orgId, saleId, productId,
      ...(creditNoteNumber ? {invoiceId, creditNoteNumber} : {}),
      quantity: d.quantity, amountMinor,
      ...(credit ? {receivableAppliedMinor: appliedMinor, refundMinor} : {}),
      refundStatus: credit && refundMinor === 0 ? "notRequired" : "pending",
      reason: d.reason.trim(), fingerprint, createdBy: uid, createdAt: now});
    tx.create(org.collection("stock_movements").doc("return_" + id),
      {organizationId: orgId, productId, type: "stockIn",
        quantity: d.quantity, balanceBefore: before, balanceAfter: after,
        reason: "Return " + id, createdBy: uid, createdAt: now});
    return {success: true, id};
  });
}
