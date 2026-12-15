import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {invoiceSnapshot} from "./invoice.snapshot";

export async function createInvoice(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const d = request.data;
  if (!d || typeof d !== "object" || Array.isArray(d) ||
      Object.keys(d).some((k) => !["organizationId", "saleId"].includes(k))) {
    throw new HttpsError("invalid-argument", "Invalid invoice request.");
  }
  const orgId = validateId(d.organizationId);
  const id = validateId(d.saleId);
  const org = db.collection("organizations").doc(orgId);
  const sale = org.collection("sales").doc(id);
  const invoices = org.collection("invoices");
  const invoice = invoices.doc(id);
  const replacement = invoices.doc();
  return db.runTransaction(async (tx) => {
    const [o, m, s, i] = await tx.getAll(
      org, org.collection("members").doc(uid), sale, invoice);
    const role = m.get("role");
    if (o.get("status") !== "active" || m.get("status") !== "active" ||
        m.get("userId") !== uid || m.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (o.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Invoice creation denied.");
    }
    if (!s.exists || s.get("organizationId") !== orgId ||
        s.get("status") !== "completed" || s.get("hasReturns") === true) {
      throw new HttpsError("failed-precondition", "Sale unavailable.");
    }
    const linkedId = s.get("invoiceId");
    if (linkedId != null) {
      const linked = linkedId === id ? i :
        await tx.get(invoices.doc(validateId(linkedId)));
      if (linked.get("organizationId") !== orgId ||
          linked.get("saleId") !== id ||
          !["draft", "issued"].includes(linked.get("status"))) {
        throw new HttpsError("failed-precondition", "Invoice link invalid.");
      }
      return {success: true, id: linked.id};
    }
    if (i.exists && (i.get("organizationId") !== orgId ||
        i.get("saleId") !== id || i.get("status") !== "void")) {
      throw new HttpsError("failed-precondition", "Invoice history invalid.");
    }
    const priorId = s.get("lastVoidInvoiceId");
    const prior = priorId == null || priorId === id ? i :
      await tx.get(invoices.doc(validateId(priorId)));
    if ((priorId != null || i.exists) &&
        (prior.get("organizationId") !== orgId ||
          prior.get("saleId") !== id || prior.get("status") !== "void")) {
      throw new HttpsError("failed-precondition", "Void draft unavailable.");
    }
    const counter = org.collection("invoiceCounters").doc("draft");
    const sequence = await tx.get(counter);
    const previous = sequence.exists ? sequence.get("lastNumber") : 0;
    if (!Number.isSafeInteger(previous) || previous < 0 ||
        previous >= Number.MAX_SAFE_INTEGER) {
      throw new HttpsError("failed-precondition", "Invoice counter invalid.");
    }
    const next = previous + 1;
    const snapshot = invoiceSnapshot(s.data()!);
    const lines = s.get("schemaVersion") === 2 ? s.get("lines") : [{
      productId: s.get("productId"), productName: s.get("productName"),
      quantity: s.get("quantity"), unitPriceMinor: s.get("unitPriceMinor"),
      discountMinor: s.get("discountMinor"),
      taxBasisPoints: s.get("taxBasisPoints"),
      totalMinor: s.get("totalMinor"),
    }];
    tx.set(counter, {lastNumber: next});
    const target = i.exists ? replacement : invoice;
    tx.create(target, {...snapshot,
      draftNumber: "DRAFT-" + String(next).padStart(6, "0"), saleId: id, lines,
      ...(prior.exists ? {replacesDraftId: prior.id,
        replacesDraftNumber: prior.get("draftNumber") ?? prior.id} : {}),
      createdBy: uid, createdAt: FieldValue.serverTimestamp()});
    tx.update(sale, {invoiceId: target.id});
    return {success: true, id: target.id};
  });
}
