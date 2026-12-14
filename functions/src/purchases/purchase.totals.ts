import {HttpsError} from "firebase-functions/v2/https";
import {validateId} from "../finance/finance.paths";
import {saleTotals} from "../sales/sales.totals";

export function purchaseLines(value: unknown) {
  if (!Array.isArray(value) || value.length < 1 || value.length > 50) {
    throw new HttpsError("invalid-argument", "Invalid purchase lines.");
  }
  const seen = new Set<string>();
  return value.map((line) => {
    if (!line || typeof line !== "object" || Array.isArray(line) ||
        Object.keys(line).some((k) => !["productId", "quantity",
          "unitCostMinor", "discountMinor", "taxBasisPoints"].includes(k))) {
      throw new HttpsError("invalid-argument", "Invalid purchase line.");
    }
    const productId = validateId(line.productId);
    if (seen.has(productId)) {
      throw new HttpsError("invalid-argument", "Duplicate product.");
    }
    seen.add(productId);
    return {productId, quantity: line.quantity,
      unitCostMinor: line.unitCostMinor, discountMinor: line.discountMinor,
      taxBasisPoints: line.taxBasisPoints,
      ...saleTotals(line.quantity, line.unitCostMinor,
        line.discountMinor, line.taxBasisPoints)};
  });
}
