import {
  DocumentSnapshot, FieldPath, Timestamp, Transaction,
} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {validateId} from "../finance/finance.paths";
import {creditSaleBalance} from "../sales/sales.creditBalance";
import {reviewInputCredit} from "./gst.inputCredit";

async function consumerCreditOrigins(tx: Transaction, org: DocumentSnapshot,
  rows: DocumentSnapshot[], gstin: string) {
  const notes = rows.filter((row) => row.get("type") === "Credit note" &&
    row.get("sellerGstin") === gstin && row.get("buyerGstin") == null &&
    row.get("stateCode") !== gstin.slice(0, 2));
  if (notes.length === 0) return new Map();
  const unavailable = () => new HttpsError("failed-precondition",
    "An original GST invoice could not be verified.");
  const returns = await tx.getAll(...notes.map((note) => {
    if (!note.id.startsWith("C-")) throw unavailable();
    return org.ref.collection("saleReturns").doc(validateId(note.id.slice(2)));
  }));
  const invoiceIds = returns.map((receipt, index) => {
    if (receipt.get("organizationId") !== org.id ||
        receipt.get("creditNoteNumber") !== notes[index].get("number")) {
      throw unavailable();
    }
    return validateId(receipt.get("invoiceId"));
  });
  const originals = await tx.getAll(...[...new Set(invoiceIds)].map((id) =>
    org.ref.collection("invoices").doc(id)));
  const byId = new Map(originals.map((invoice) => [invoice.id, invoice]));
  return new Map(notes.map((note, index) => {
    const invoice = byId.get(invoiceIds[index]);
    const gst = invoice?.get("gst");
    const date = invoice?.get("issuedAt");
    const totalMinor = invoice?.get("totalMinor");
    if (invoice?.get("organizationId") !== org.id ||
        invoice.get("status") !== "issued" ||
        invoice.get("invoiceNumber") !== note.get("originalNumber") ||
        gst?.sellerGstin !== gstin || gst.buyerGstin != null ||
        gst.stateCode !== note.get("stateCode") ||
        !(date instanceof Timestamp) ||
        date.toMillis() > note.get("date").toMillis() ||
        !Number.isSafeInteger(totalMinor) || totalMinor <= 0) {
      throw unavailable();
    }
    return [note.id, {originalInvoiceDate: date.toMillis(),
      originalInvoiceTotalMinor: totalMinor}];
  }));
}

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
    if (request.data?.gstInputCredit !== undefined) {
      return reviewInputCredit(tx, organization, request.data.gstInputCredit);
    }
    if (request.data?.gstRegister !== undefined) {
      const {start, end, after, includeConsumerCreditOrigins} =
        request.data.gstRegister ?? {};
      const day = 86400000;
      if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end) ||
          start < Date.UTC(2017, 6, 1) - 330 * 60000 ||
          end > Date.UTC(2101, 0, 1) || end <= start ||
          end - start > 366 * day ||
          (includeConsumerCreditOrigins !== undefined &&
            typeof includeConsumerCreditOrigins !== "boolean")) {
        throw new HttpsError("invalid-argument", "Choose a valid GST period.");
      }
      const register = org.collection("outwardGstDocuments");
      let query = register.where("date", ">=", Timestamp.fromMillis(start))
        .where("date", "<", Timestamp.fromMillis(end)).orderBy("date")
        .orderBy(FieldPath.documentId()).limit(101);
      if (after !== undefined) {
        const cursor = await tx.get(register.doc(validateId(after)));
        if (cursor.get("organizationId") !== orgId) {
          throw new HttpsError("invalid-argument", "Invalid register page.");
        }
        query = query.startAfter(cursor);
      }
      const page = await tx.get(query);
      const rows = page.docs.slice(0, 100);
      const gstin = organization.get("gstin");
      const origins = includeConsumerCreditOrigins &&
        typeof gstin === "string" && /^[0-9A-Z]{15}$/.test(gstin) ?
        await consumerCreditOrigins(tx, organization, rows, gstin) : new Map();
      return {next: page.size > 100 ? page.docs[99].id : null,
        documents: rows.map((doc) => {
          const {organizationId, date, ...document} = doc.data();
          if (organizationId !== orgId) {
            throw new HttpsError("failed-precondition", "GST scope mismatch.");
          }
          return {...document, date: date.toMillis(), ...origins.get(doc.id)};
        })};
    }
    if (request.data?.creditNotesFor !== undefined) {
      const id = validateId(request.data.creditNotesFor);
      const invoice = org.collection("invoices").doc(id);
      const parent = await tx.get(invoice);
      if (parent.get("organizationId") !== orgId ||
          parent.get("status") !== "issued") {
        throw new HttpsError("failed-precondition", "Invoice unavailable.");
      }
      let query = invoice.collection("creditNotes").orderBy("createdAt", "desc")
        .orderBy(FieldPath.documentId(), "desc").limit(51);
      if (request.data.after !== undefined) {
        const cursor = await tx.get(invoice.collection("creditNotes")
          .doc(validateId(request.data.after)));
        if (cursor.get("organizationId") !== orgId ||
            cursor.get("invoiceId") !== id) {
          throw new HttpsError("invalid-argument", "Invalid credit note page.");
        }
        query = query.startAfter(cursor);
      }
      const page = await tx.get(query);
      return {next: page.size > 50 ? page.docs[49].id : null,
        notes: page.docs.slice(0, 50).map((doc) => {
          const note = doc.data();
          if (note.organizationId !== orgId || note.invoiceId !== id) {
            throw new HttpsError("failed-precondition", "Credit scope error.");
          }
          return {number: note.number, quantity: note.quantity,
            amountMinor: note.amountMinor, gst: note.gst ?? null,
            productName: note.productName ?? note.productId,
            reason: note.reason, issuedAt: note.createdAt.toMillis()};
        })};
    }
    const invoices = org.collection("invoices");
    let query = invoices.orderBy("createdAt", "desc")
      .orderBy(FieldPath.documentId(), "desc").limit(100);
    if (request.data?.afterInvoice !== undefined) {
      const cursor = await tx.get(invoices.doc(
        validateId(request.data.afterInvoice)));
      if (cursor.get("organizationId") !== orgId) {
        throw new HttpsError("invalid-argument", "Invalid invoice page.");
      }
      query = query.startAfter(cursor);
    }
    const snapshot = await tx.get(query);
    const saleIds = new Set(snapshot.docs.flatMap((doc) => {
      const saleId = doc.get("saleId");
      return doc.get("status") === "issued" && typeof saleId === "string" ?
        [validateId(saleId)] : [];
    }));
    const sales = saleIds.size > 0 ? await tx.getAll(...[...saleIds].map((id) =>
      org.collection("sales").doc(id))) : [];
    const salesById = new Map(sales.map((sale) => [sale.id, sale.data()]));
    const customerIds = new Set(snapshot.docs.flatMap((doc) => {
      const customerId = doc.get("customerId");
      return doc.get("status") === "draft" && typeof customerId === "string" ?
        [validateId(customerId)] : [];
    }));
    const customers = customerIds.size ? await tx.getAll(...[...customerIds]
      .map((id) => org.collection("customers").doc(id))) : [];
    const buyers = new Map(customers.filter((customer) =>
      customer.get("organizationId") === orgId)
      .map((customer) => [customer.id, customer.data()]));
    return snapshot.docs.map((doc) => {
      const invoice = doc.data();
      if (invoice.organizationId !== orgId) {
        throw new HttpsError("failed-precondition", "Invoice scope mismatch.");
      }
      const sale = salesById.get(invoice.saleId);
      const correction = invoice.commercialCorrection;
      const buyer = invoice.status === "draft" ?
        buyers.get(invoice.customerId) : undefined;
      const total = invoice.totalMinor;
      const balance = invoice.status === "issued" &&
        sale?.organizationId === orgId && sale.invoiceId === doc.id &&
        sale.status === "completed" && sale.paymentMethod === "credit" &&
        sale.totalMinor === total &&
        (!sale.hasReturns || sale.receivableReturnedMinor !== undefined) ?
        creditSaleBalance(sale) : null;
      const creditBalance = balance ? {
        paidMinor: balance.paid, dueMinor: balance.due,
        ...(balance.returned ? {returnedMinor: balance.returned,
          refundMinor: balance.refunds} : {}),
      } : null;
      return {
        id: doc.id,
        saleId: invoice.saleId ?? null,
        replacesDraftNumber: invoice.replacesDraftNumber ?? null,
        voidReason: invoice.voidReason ?? null,
        commercialCorrection: correction ? {
          revision: correction.revision,
          reference: correction.reference,
          paymentTerms: correction.paymentTerms,
          reason: correction.reason,
          createdAt: correction.createdAt.toMillis(),
        } : null,
        draftNumber: invoice.draftNumber,
        invoiceNumber: invoice.invoiceNumber ?? null,
        sellerName: invoice.sellerName ?? orgId,
        buyerName: invoice.buyerName ?? buyer?.name ?? invoice.customerId ??
          "Walk-in customer",
        ...(buyer ? {gstBuyer: {name: buyer.name ?? "",
          gstin: buyer.gstin ?? "", address: buyer.billingAddress ?? ""}} : {}),
        issuedAt: invoice.issuedAt?.toMillis() ?? null,
        creditedMinor: invoice.creditedMinor ?? 0,
        creditNoteCount: invoice.creditNoteCount ?? 0,
        creditBalance,
        status: invoice.status,
        totalMinor: invoice.totalMinor,
        taxMinor: invoice.taxMinor,
        gst: invoice.gst ?? null,
        lines: invoice.lines,
        reference: invoice.reference ?? "",
        paymentTerms: invoice.paymentTerms ?? "",
        revision: invoice.revision ?? 0,
      };
    });
  }, {readOnly: true});
}
