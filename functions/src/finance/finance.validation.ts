
import {HttpsError} from "firebase-functions/v2/https";

import {validateId} from "./finance.paths";

import {
  ACCOUNT_TYPES,
  TRANSACTION_TYPES,
  CreateAccountInput,
  CreateTransactionInput,
  FinancialAccountType,
  TransactionType,
} from "./finance.types";

export function requireObject(
  value: unknown
): Record<string, unknown> {
  if (
    typeof value !== "object" ||
    value === null ||
    Array.isArray(value)
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Invalid request data."
    );
  }

  return value as Record<string, unknown>;
}

export function requireString(
  value: unknown,
  field: string,
  maxLength = 200
): string {
  if (
    typeof value !== "string" ||
    value.trim().length === 0 ||
    value.trim().length > maxLength
  ) {
    throw new HttpsError(
      "invalid-argument",
      `Invalid ${field}.`
    );
  }

  return value.trim();
}

export function optionalString(
  value: unknown,
  field: string,
  maxLength = 500
): string | null {
  if (value === undefined || value === null) {
    return null;
  }

  return requireString(value, field, maxLength);
}

export function optionalId(
  value: unknown
): string | null {
  if (value === undefined || value === null) {
    return null;
  }

  return validateId(value);
}

export function requireInteger(
  value: unknown,
  field: string,
  minimum = Number.MIN_SAFE_INTEGER,
  maximum = Number.MAX_SAFE_INTEGER
): number {
  if (
    typeof value !== "number" ||
    !Number.isSafeInteger(value) ||
    value < minimum ||
    value > maximum
  ) {
    throw new HttpsError(
      "invalid-argument",
      `Invalid ${field}.`
    );
  }

  return value;
}

export function requireCurrency(
  value: unknown
): string {
  const currency = requireString(
    value,
    "currency",
    3
  );

  // NEXU MVP supports INR only.
  if (currency !== "INR") {
    throw new HttpsError(
      "invalid-argument",
      "Only INR is currently supported."
    );
  }

  return currency;
}

export function requireAccountType(
  value: unknown
): FinancialAccountType {
  if (
    typeof value !== "string" ||
    !ACCOUNT_TYPES.includes(
      value as FinancialAccountType
    )
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Invalid account type."
    );
  }

  return value as FinancialAccountType;
}

export function requireTransactionType(
  value: unknown
): TransactionType {
  if (
    typeof value !== "string" ||
    !TRANSACTION_TYPES.includes(
      value as TransactionType
    )
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Invalid transaction type."
    );
  }

  return value as TransactionType;
}

export function validateCreateAccount(
  raw: unknown
): CreateAccountInput {
  const data = requireObject(raw);

  const type = requireAccountType(data.type);

  const openingBalanceMinor = requireInteger(
    data.openingBalanceMinor,
    "opening balance"
  );

  if (
    type !== "creditCard" &&
    openingBalanceMinor < 0
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Opening balance cannot be negative."
    );
  }

  const lastFourDigits = optionalString(
    data.lastFourDigits,
    "last four digits",
    4
  );

  if (
    lastFourDigits !== null &&
    !/^\d{4}$/.test(lastFourDigits)
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Enter exactly four digits."
    );
  }

  return {
    organizationId: validateId(data.organizationId),

    accountId: validateId(data.accountId),

    name: requireString(data.name, "account name", 80),

    type,

    currency: requireCurrency(data.currency),

    openingBalanceMinor,

    institutionName: optionalString(
      data.institutionName,
      "institution name",
      100
    ),

    lastFourDigits,

    description: optionalString(
      data.description,
      "description",
      500
    ),

    iconKey: requireString(
      data.iconKey ?? "wallet",
      "icon key",
      50
    ),

    colorValue: requireInteger(
      data.colorValue ?? 0xFF0D9488,
      "color value",
      0,
      0xFFFFFFFF
    ),
  };
}

export function validateCreateTransaction(
  raw: unknown
): CreateTransactionInput {
  const data = requireObject(raw);

  const type = requireTransactionType(data.type);

  const accountId = validateId(data.accountId);

  const destinationAccountId = optionalId(
    data.destinationAccountId
  );

  const categoryId = optionalId(data.categoryId);

  if (type === "transfer") {
    if (!destinationAccountId) {
      throw new HttpsError(
        "invalid-argument",
        "Destination account is required."
      );
    }

    if (accountId === destinationAccountId) {
      throw new HttpsError(
        "invalid-argument",
        "Source and destination must differ."
      );
    }

    if (categoryId !== null) {
      throw new HttpsError(
        "invalid-argument",
        "Transfers cannot have categories."
      );
    }
  } else if (destinationAccountId !== null) {
    throw new HttpsError(
      "invalid-argument",
      "Only transfers support a destination."
    );
  }

  const transactionDate = requireInteger(
    data.transactionDate,
    "transaction date",
    0,
    Date.now() + 5 * 60 * 1000
  );

  return {
    organizationId: validateId(data.organizationId),

    transactionId: validateId(data.transactionId),

    accountId,

    destinationAccountId,

    categoryId,

    type,

    amountMinor: requireInteger(
      data.amountMinor,
      "transaction amount",
      1
    ),

    currency: requireCurrency(data.currency),

    title: requireString(
      data.title,
      "transaction title",
      150
    ),

    description: optionalString(
      data.description,
      "description",
      500
    ),

    referenceNumber: optionalString(
      data.referenceNumber,
      "reference number",
      100
    ),

    transactionDate,
  };
}
