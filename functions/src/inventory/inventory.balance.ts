import {HttpsError} from "firebase-functions/v2/https";

export type StockMovementType = "stockIn" | "stockOut";

export function calculateStock(
  current: number,
  quantity: number,
  type: StockMovementType
): number {
  if (!Number.isSafeInteger(current) || current < 0 ||
      !Number.isSafeInteger(quantity) || quantity <= 0 ||
      (type !== "stockIn" && type !== "stockOut")) {
    throw new HttpsError("invalid-argument", "Invalid stock movement.");
  }
  const next = type === "stockIn" ? current + quantity : current - quantity;
  if (!Number.isSafeInteger(next) || next < 0) {
    throw new HttpsError("failed-precondition", "Stock balance out of range.");
  }
  return next;
}
