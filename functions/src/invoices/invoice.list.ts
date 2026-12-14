import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";

export async function listInvoices(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const orgId = validateId(request.data?.organizationId);
  const org = db.collection("organizations").doc(orgId);
  return db.runTransaction(async (tx) => {
    const [organization, member] = await tx.getAll(
      org, org.collection("members").doc(uid));
    const role = member.get("role");
    if (organization.get("status") !== "active" ||
        member.get("status") !== "active" || member.get("userId") !== uid ||
        member.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (organization.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Invoice access denied.");
    }
    const snapshot = await tx.get(org.collection("invoices")
      .orderBy("createdAt", "desc").limit(100));
    return snapshot.docs.map((doc) => {
      const invoice = doc.data();
      if (invoice.organizationId !== orgId) {
        throw new HttpsError("failed-precondition", "Invoice scope mismatch.");
      }
      return {
        id: doc.id,
        draftNumber: invoice.draftNumber,
        invoiceNumber: invoice.invoiceNumber ?? null,
        sellerName: invoice.sellerName ?? orgId,
        buyerName: invoice.buyerName ?? invoice.customerId ??
          "Walk-in customer",
        issuedAt: invoice.issuedAt?.toMillis() ?? null,
        creditedMinor: invoice.creditedMinor ?? 0,
        creditNoteCount: invoice.creditNoteCount ?? 0,
        status: invoice.status,
        totalMinor: invoice.totalMinor,
        taxMinor: invoice.taxMinor,
        lines: invoice.lines,
        reference: invoice.reference ?? "",
        paymentTerms: invoice.paymentTerms ?? "",
        revision: invoice.revision ?? 0,
      };
    });
  }, {readOnly: true});
}
