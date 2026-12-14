
import {HttpsError} from "firebase-functions/v2/https";

export function validateId(value: unknown): string {
  if (
    typeof value !== "string" ||
    value.trim().length === 0 ||
    value.includes("/") ||
    value === "." ||
    value === ".." ||
    /^__.*__$/.test(value) ||
    Buffer.byteLength(value, "utf8") > 1500
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Invalid document identifier."
    );
  }

  return value;
}

export const FinancePaths = {
  organization(orgId: string): string {
    return `organizations/${validateId(orgId)}`;
  },

  account(orgId: string, accountId: string): string {
    return `organizations/${validateId(orgId)}` +
      `/financialAccounts/${validateId(accountId)}`;
  },

  transaction(orgId: string, txnId: string): string {
    return `organizations/${validateId(orgId)}` +
      `/financialTransactions/${validateId(txnId)}`;
  },

  category(orgId: string, categoryId: string): string {
    return `organizations/${validateId(orgId)}` +
      `/transactionCategories/${validateId(categoryId)}`;
  },

  auditLogs(orgId: string): string {
    return `organizations/${validateId(orgId)}` +
      "/financeAuditLogs";
  },
};
