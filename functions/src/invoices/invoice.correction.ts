import {DocumentReference, FieldValue} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {authorizeFinance} from "../finance/finance.operations";

export async function recordInvoiceCorrection(
  invoice: DocumentReference, orgId: string, uid: string, expected: number,
  reference: string, paymentTerms: string, reason: string
) {
  const revision = expected + 1;
  const record = invoice.collection("commercialCorrections")
    .doc(String(revision));
  return db.runTransaction(async (tx) => {
    await authorizeFinance(tx, orgId, uid);
    const [issued, previous] = await tx.getAll(invoice, record);
    if (issued.get("organizationId") !== orgId ||
        issued.get("status") !== "issued") {
      throw new HttpsError("failed-precondition", "Issued invoice required.");
    }
    if (previous.exists) {
      if (previous.get("reference") !== reference ||
          previous.get("paymentTerms") !== paymentTerms ||
          previous.get("reason") !== reason) {
        throw new HttpsError("aborted", "Invoice correction changed. Refresh.");
      }
      return {success: true, id: invoice.id};
    }
    if ((issued.get("correctionRevision") ?? 0) !== expected) {
      throw new HttpsError("aborted", "Invoice correction changed. Refresh.");
    }
    const correction = {revision, reference, paymentTerms, reason, uid,
      createdAt: FieldValue.serverTimestamp()};
    tx.create(record, {...correction, organizationId: orgId,
      invoiceId: invoice.id});
    tx.update(invoice, {correctionRevision: revision,
      commercialCorrection: correction});
    return {success: true, id: invoice.id};
  });
}
