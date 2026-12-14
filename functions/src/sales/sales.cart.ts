import {HttpsError} from "firebase-functions/v2/https";
import {validateId} from "../finance/finance.paths";
import {saleTotals} from "./sales.totals";

export function normalizeCart(value: unknown) {
  if (!Array.isArray(value) || value.length < 1 || value.length > 50) {
    throw new HttpsError("invalid-argument", "Cart must contain 1–50 lines.");
  }
  const seen = new Set<string>();
  return value.map((line) => {
    if (!line || typeof line !== "object" || Array.isArray(line) ||
        Object.keys(line).some((key) => ![
          "productId", "quantity", "discountMinor", "taxBasisPoints",
        ].includes(key))) {
      throw new HttpsError("invalid-argument", "Invalid cart line.");
    }
    const productId = validateId(line.productId);
    if (seen.has(productId)) {
      throw new HttpsError("invalid-argument", "Duplicate cart product.");
    }
    seen.add(productId);
    if (!Number.isSafeInteger(line.quantity) || line.quantity <= 0 ||
        !Number.isSafeInteger(line.discountMinor) || line.discountMinor < 0 ||
        !Number.isSafeInteger(line.taxBasisPoints) ||
        line.taxBasisPoints < 0 || line.taxBasisPoints > 10000) {
      throw new HttpsError("invalid-argument", "Invalid cart amounts.");
    }
    return {productId, quantity: Number(line.quantity),
      discountMinor: Number(line.discountMinor),
      taxBasisPoints: Number(line.taxBasisPoints)};
  });
}

export function cartTotals(lines: ReturnType<typeof saleTotals>[]) {
  const sum = {grossMinor: 0, taxableMinor: 0, taxMinor: 0, totalMinor: 0};
  for (const line of lines) {
    sum.grossMinor += line.grossMinor;
    sum.taxableMinor += line.taxableMinor;
    sum.taxMinor += line.taxMinor;
    sum.totalMinor += line.totalMinor;
    if (Object.values(sum).some((v) => !Number.isSafeInteger(v))) {
      throw new HttpsError("invalid-argument", "Cart total exceeds limit.");
    }
  }
  return sum;
}
