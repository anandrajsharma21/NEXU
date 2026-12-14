
export const ACCOUNT_TYPES = [
  "cash",
  "bank",
  "upi",
  "wallet",
  "creditCard",
  "other",
] as const;

export type FinancialAccountType =
  typeof ACCOUNT_TYPES[number];

export const TRANSACTION_TYPES = [
  "income",
  "expense",
  "transfer",
] as const;

export type TransactionType =
  typeof TRANSACTION_TYPES[number];

export type TransactionStatus =
  | "pending"
  | "completed"
  | "cancelled"
  | "reversed";

export interface CreateAccountInput {
  organizationId: string;
  accountId: string;

  name: string;
  type: FinancialAccountType;
  currency: string;

  openingBalanceMinor: number;

  institutionName: string | null;
  lastFourDigits: string | null;
  description: string | null;

  iconKey: string;
  colorValue: number;
}

export interface CreateTransactionInput {
  organizationId: string;
  transactionId: string;

  accountId: string;
  destinationAccountId: string | null;
  categoryId: string | null;

  type: TransactionType;

  amountMinor: number;
  currency: string;

  title: string;
  description: string | null;
  referenceNumber: string | null;

  transactionDate: number;
}

export interface ArchiveAccountInput {
  organizationId: string;
  accountId: string;
}

export interface ReverseTransactionInput {
  organizationId: string;
  transactionId: string;
  reason: string;
}

export interface InitializeCategoriesInput {
  organizationId: string;
}

export interface FinanceOperationResult {
  success: boolean;
  id: string;
}
