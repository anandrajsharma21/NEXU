import {HttpsError} from "firebase-functions/v2/https";

export function returnEntitlement(totalMinor: number, sold: number,
  previouslyReturned: number, quantity: number): number {
  if (![totalMinor, sold, previouslyReturned, quantity].every(
    Number.isSafeInteger) || totalMinor < 0 || sold <= 0 ||
    previouslyReturned < 0 || quantity <= 0 ||
    previouslyReturned > sold || quantity > sold - previouslyReturned) {
    throw new HttpsError("invalid-argument", "Invalid return quantity.");
  }
  const cumulative = (units: number) =>
    BigInt(totalMinor) * BigInt(units) / BigInt(sold);
  return Number(cumulative(previouslyReturned + quantity) -
    cumulative(previouslyReturned));
}
