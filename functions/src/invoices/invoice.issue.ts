import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {authorizeFinance, financeActor} from "../finance/finance.operations";
import {validateId} from "../finance/finance.paths";
import {requireInteger} from "../finance/finance.validation";

export async function issueInvoice(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const id = validateId(request.data?.invoiceId);
  const revision = requireInteger(request.data?.revision, "revision", 0);
  const org = db.collection("organizations").doc(orgId);
  const invoice = org.collection("invoices").doc(id);
  const local = new Date(Date.now() + 330 * 60000);
  const year = local.getUTCFullYear() - (local.getUTCMonth() < 3 ? 1 : 0);
  const sequence = org.collection("invoiceCounters").doc("issued-" + year);
  return db.runTransaction(async (tx) => {
    await authorizeFinance(tx, orgId, uid);
    const [draft, sale, counter] = await tx.getAll(invoice,
      org.collection("sales").doc(id), sequence);
    if (draft.get("organizationId") !== orgId || draft.get("saleId") !== id ||
        sale.get("organizationId") !== orgId || sale.get("invoiceId") !== id ||
        sale.get("status") !== "completed") {
      throw new HttpsError("failed-precondition", "Invoice link unavailable.");
    }
    if (draft.get("status") === "issued" &&
        draft.get("issuedRevision") === revision) {
      return {success: true, id, number: draft.get("invoiceNumber")};
    }
    if (draft.get("status") !== "draft" || sale.get("hasReturns") === true ||
        (draft.get("revision") ?? 0) !== revision) {
      throw new HttpsError("failed-precondition", "Refresh the invoice.");
    }
    const previous = counter.exists ? counter.get("lastNumber") : 0;
    if (!Number.isSafeInteger(previous) || previous < 0 ||
        previous >= 99999999) {
      throw new HttpsError("failed-precondition", "Invoice series exhausted.");
    }
    const number = year + "/" + String(previous + 1).padStart(8, "0");
    const seller = await tx.get(org);
    const customerId = draft.get("customerId");
    const buyer = customerId ? await tx.get(org.collection("customers")
      .doc(validateId(customerId))) : null;
    tx.set(sequence, {lastNumber: previous + 1});
    tx.update(sale.ref, {invoiceNumber: number});
    tx.update(invoice, {status: "issued", invoiceNumber: number, issuedBy: uid,
      sellerName: seller.get("name") ?? orgId,
      buyerName: buyer?.get("name") ?? customerId ?? "Walk-in customer",
      issuedRevision: revision, issuedAt: FieldValue.serverTimestamp()});
    return {success: true, id, number};
  });
}
