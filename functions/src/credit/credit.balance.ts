import {HttpsError} from "firebase-functions/v2/https";

export type CreditKind = "receivable" | "payable";

export function positiveMinor(value: unknown): number {
  if (typeof value !== "number" || !Number.isSafeInteger(value) || value <= 0) {
    throw new HttpsError("invalid-argument",
      "Invalid positive minor-unit amount.");
  }
  return value;
}

export function outstandingMinor(original: unknown, settled: unknown): number {
  const amount = positiveMinor(original);
  if (typeof settled !== "number" || !Number.isSafeInteger(settled) ||
      settled < 0 || settled > amount) {
    throw new HttpsError("failed-precondition", "Invalid settled amount.");
  }
  return amount - settled;
}

export function applySettlement(
  original: unknown, settled: unknown, payment: unknown
) {
  const remaining = outstandingMinor(original, settled);
  const amount = positiveMinor(payment);
  if (amount > remaining) {
    throw new HttpsError("failed-precondition",
      "Payment exceeds outstanding amount.");
  }
  const outstanding = remaining - amount;
  return {
    settledMinor: positiveMinor(original) - outstanding,
    outstandingMinor: outstanding,
    status: outstanding === 0 ? "paid" : "partial",
  };
}
