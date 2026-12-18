import {
  DocumentReference, DocumentSnapshot, Transaction,
} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {validateId} from "../finance/finance.paths";
import {isSupplierBillDate, supplierBillKey} from "../purchases/purchase.bill";

export async function reviewInputCredit(
  tx: Transaction, organization: DocumentSnapshot, input: unknown
) {
  const {gstin, rows} = (input ?? {}) as Record<string, unknown>;
  const org = organization.ref;
  if (typeof gstin !== "string" || !/^[0-9A-Z]{15}$/.test(gstin) ||
      organization.get("gstin") !== gstin || !Array.isArray(rows) ||
      rows.length === 0 || rows.length > 50) {
    throw new HttpsError("invalid-argument", "Check the workspace GSTIN.");
  }
  const records = rows.map((row) => {
    const {supplierGstin, number, totalMinor, taxMinor, billDate} = row ?? {};
    return {supplierGstin, number, totalMinor, taxMinor, billDate};
  });
  for (const record of records) {
    if (typeof record.supplierGstin !== "string" ||
        !/^[0-9A-Z]{15}$/.test(record.supplierGstin) ||
        typeof record.number !== "string" ||
        !record.number.trim() || record.number.length > 40 ||
        (record.billDate !== undefined &&
          !isSupplierBillDate(record.billDate)) ||
        ![record.totalMinor, record.taxMinor].every((value) =>
          Number.isSafeInteger(value) && value >= 0) ||
        record.taxMinor > record.totalMinor) {
      throw new HttpsError("invalid-argument", "Invalid GSTR-2B bill.");
    }
  }
  const gstins = [...new Set(records.map((record) => record.supplierGstin))];
  const suppliers = await Promise.all(gstins.map((id) => tx.get(
    org.collection("suppliers").where("gstin", "==", id).limit(2))));
  const directory = new Map(gstins.map((id, index) => [id, suppliers[index]]));
  const uniqueRefs = (refs: DocumentReference[]) =>
    [...new Map(refs.map((ref) => [ref.id, ref])).values()];
  const bills = records.map((record) => {
    const supplier = directory.get(record.supplierGstin)!;
    if (supplier.size !== 1 ||
        supplier.docs[0].get("organizationId") !== org.id) return null;
    const supplierId = supplier.docs[0].id;
    return {supplierId, ref: org.collection("purchaseBillKeys").doc(
      supplierBillKey(supplierId, record.number))};
  });
  const keys = uniqueRefs(bills.flatMap((bill) => bill ? [bill.ref] : []));
  const indexed = new Map((keys.length ? await tx.getAll(...keys) : [])
    .map((key) => [key.id, key]));
  const receipts = bills.map((bill) => {
    const key = bill && indexed.get(bill.ref.id);
    return key && key.get("supplierId") === bill?.supplierId &&
      typeof key.get("purchaseId") === "string" ?
      org.collection("purchases").doc(validateId(key.get("purchaseId"))) : null;
  });
  const refs = uniqueRefs(receipts.flatMap((receipt) =>
    receipt ? [receipt] : []));
  const purchases = new Map((refs.length ? await tx.getAll(...refs) : [])
    .map((purchase) => [purchase.id, purchase]));
  return records.map((record, index) => {
    const ref = receipts[index];
    const purchase = ref ? purchases.get(ref.id) : undefined;
    if (!purchase || purchase.get("organizationId") !== org.id ||
        purchase.get("supplierId") !== bills[index]?.supplierId ||
        purchase.get("status") !== "received") {
      return {status: "unmatched"};
    }
    const ledgerTotalMinor = purchase.get("totalMinor");
    const ledgerTaxMinor = purchase.get("taxMinor");
    const returnedMinor = purchase.get("returnedMinor") ?? 0;
    const ledgerBillDate = purchase.get("billDate");
    const hasLedgerBillDate = isSupplierBillDate(ledgerBillDate);
    const billDateMatch = record.billDate && hasLedgerBillDate ?
      (record.billDate === ledgerBillDate ? "match" : "mismatch") :
      "unverified";
    return {status: returnedMinor > 0 ? "return-review" :
      (ledgerTotalMinor === record.totalMinor &&
      ledgerTaxMinor === record.taxMinor ? "amounts-match" : "amounts-differ"),
    ledgerTotalMinor: ledgerTotalMinor ?? null,
    ledgerTaxMinor: ledgerTaxMinor ?? null, returnedMinor,
    ledgerBillDate: hasLedgerBillDate ? ledgerBillDate : null,
    billDateMatch};
  });
}
