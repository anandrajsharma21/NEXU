import {HttpsError} from "firebase-functions/v2/https";

export function saleTotals(
  quantity: number, unitPriceMinor: number,
  discountMinor: number, taxBasisPoints: number
) {
  const values = [quantity, unitPriceMinor, discountMinor, taxBasisPoints];
  if (values.some((v) => !Number.isSafeInteger(v) || v < 0) ||
      quantity === 0 || taxBasisPoints > 10000) {
    throw new HttpsError("invalid-argument", "Invalid sale amounts.");
  }
  const gross = BigInt(quantity) * BigInt(unitPriceMinor);
  const taxable = gross - BigInt(discountMinor);
  if (taxable < BigInt(0)) {
    throw new HttpsError("invalid-argument", "Discount exceeds gross.");
  }
  const tax = (taxable * BigInt(taxBasisPoints) + BigInt(5000)) /
    BigInt(10000);
  const total = taxable + tax;
  if ([gross, taxable, tax, total].some(
    (v) => v > BigInt(Number.MAX_SAFE_INTEGER))) {
    throw new HttpsError("invalid-argument", "Sale amount exceeds limit.");
  }
  return {grossMinor: Number(gross), taxableMinor: Number(taxable),
    taxMinor: Number(tax), totalMinor: Number(total)};
}
