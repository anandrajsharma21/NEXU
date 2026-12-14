
import {HttpsError} from "firebase-functions/v2/https";

export type TransactionType =
  "income" | "expense" | "transfer";

export interface BalanceInput {
  type: TransactionType;
  amountMinor: number;
  sourceBalanceMinor: number;
  destinationBalanceMinor?: number;
  allowNegativeBalance?: boolean;
}

export interface BalanceResult {
  sourceBalanceMinor: number;
  destinationBalanceMinor?: number;
}

function validateBalance(balance: number): void {
  if (!Number.isSafeInteger(balance)) {
    throw new HttpsError(
      "failed-precondition",
      "Account balance exceeds supported limits."
    );
  }
}

export function calculateBalance(
  input: BalanceInput
): BalanceResult {
  const {
    type,
    amountMinor,
    sourceBalanceMinor,
    destinationBalanceMinor,
    allowNegativeBalance = false,
  } = input;

  if (
    !Number.isSafeInteger(amountMinor) ||
    amountMinor <= 0
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Transaction amount must be a positive integer."
    );
  }

  validateBalance(sourceBalanceMinor);

  if (destinationBalanceMinor !== undefined) {
    validateBalance(destinationBalanceMinor);
  }

  if (type === "income") {
    const updated = sourceBalanceMinor + amountMinor;

    validateBalance(updated);

    return {
      sourceBalanceMinor: updated,
    };
  }

  if (type !== "expense" && type !== "transfer") {
    throw new HttpsError(
      "invalid-argument",
      "Invalid transaction type."
    );
  }

  const updatedSource =
    sourceBalanceMinor - amountMinor;

  validateBalance(updatedSource);

  if (!allowNegativeBalance && updatedSource < 0) {
    throw new HttpsError(
      "failed-precondition",
      "Insufficient account balance."
    );
  }

  if (type === "expense") {
    return {
      sourceBalanceMinor: updatedSource,
    };
  }

  if (destinationBalanceMinor === undefined) {
    throw new HttpsError(
      "invalid-argument",
      "Destination account is required."
    );
  }

  const updatedDestination =
    destinationBalanceMinor + amountMinor;

  validateBalance(updatedDestination);

  return {
    sourceBalanceMinor: updatedSource,
    destinationBalanceMinor: updatedDestination,
  };
}
