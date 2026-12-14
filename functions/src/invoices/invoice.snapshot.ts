import {HttpsError} from "firebase-functions/v2/https";

export function invoiceSnapshot(sale: Record<string, unknown>) {
  if (sale.status !== "completed" ||
      typeof sale.organizationId !== "string") {
    throw new HttpsError("failed-precondition", "Sale unavailable.");
  }
  const amounts = ["grossMinor", "taxableMinor", "taxMinor", "totalMinor"];
  for (const key of amounts) {
    const amount = sale[key];
    if (typeof amount !== "number" || !Number.isSafeInteger(amount) ||
        amount < 0) {
      throw new HttpsError("failed-precondition", "Invalid sale totals.");
    }
  }
  if (Number(sale.taxableMinor) + Number(sale.taxMinor) !== sale.totalMinor ||
      Number(sale.taxableMinor) > Number(sale.grossMinor)) {
    throw new HttpsError("failed-precondition", "Unbalanced sale totals.");
  }
  return {
    organizationId: sale.organizationId,
    customerId: sale.customerId ?? null,
    grossMinor: sale.grossMinor,
    taxableMinor: sale.taxableMinor,
    taxMinor: sale.taxMinor,
    totalMinor: sale.totalMinor,
    currency: "INR",
    status: "draft",
    schemaVersion: 1,
  };
}
