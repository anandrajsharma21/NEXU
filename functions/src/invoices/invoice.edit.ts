import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {recordInvoiceCorrection} from "./invoice.correction";

export async function editInvoice(request: CallableRequest) {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verified sign-in required.");
  }
  const uid = validateId(request.auth.uid);
  const data = request.data;
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).some((key) => !["organizationId", "invoiceId",
        "revision", "reference", "paymentTerms",
        "correctionReason"].includes(key)) ||
      !Number.isSafeInteger(data.revision) || data.revision < 0 ||
      data.revision >= Number.MAX_SAFE_INTEGER ||
      typeof data.reference !== "string" ||
      data.reference.trim().length > 120 ||
      typeof data.paymentTerms !== "string" ||
      data.paymentTerms.trim().length > 500) {
    throw new HttpsError("invalid-argument", "Invalid invoice draft details.");
  }
  const orgId = validateId(data.organizationId);
  const invoiceId = validateId(data.invoiceId);
  const reference = data.reference.trim();
  const paymentTerms = data.paymentTerms.trim();
  const org = db.collection("organizations").doc(orgId);
  const invoice = org.collection("invoices").doc(invoiceId);
  if (data.correctionReason !== undefined) {
    if (typeof data.correctionReason !== "string" ||
        !data.correctionReason.trim() ||
        data.correctionReason.trim().length > 500) {
      throw new HttpsError("invalid-argument", "Enter a correction reason.");
    }
    return recordInvoiceCorrection(invoice, orgId, uid, data.revision,
      reference, paymentTerms, data.correctionReason.trim());
  }
  return db.runTransaction(async (tx) => {
    const [organization, member, draft] = await tx.getAll(
      org, org.collection("members").doc(uid), invoice);
    const role = member.get("role");
    if (organization.get("status") !== "active" ||
        member.get("status") !== "active" || member.get("userId") !== uid ||
        member.get("organizationId") !== orgId ||
        !["owner", "admin"].includes(role) ||
        (role === "owner") !== (organization.get("ownerId") === uid)) {
      throw new HttpsError("permission-denied", "Invoice editing denied.");
    }
    if (!draft.exists || draft.get("organizationId") !== orgId ||
        draft.get("status") !== "draft") {
      throw new HttpsError("failed-precondition", "Invoice draft unavailable.");
    }
    const revision = draft.get("revision") ?? 0;
    if (!Number.isSafeInteger(revision) || revision < 0 ||
        revision >= Number.MAX_SAFE_INTEGER) {
      throw new HttpsError("failed-precondition", "Invalid invoice revision.");
    }
    if (reference === (draft.get("reference") ?? "") &&
        paymentTerms === (draft.get("paymentTerms") ?? "")) {
      return {success: true, id: invoiceId};
    }
    if (revision !== data.revision) {
      throw new HttpsError("aborted", "Draft changed. Refresh and try again.");
    }
    tx.update(invoice, {reference, paymentTerms, revision: revision + 1,
      updatedAt: FieldValue.serverTimestamp(), updatedBy: uid});
    return {success: true, id: invoiceId};
  });
}
