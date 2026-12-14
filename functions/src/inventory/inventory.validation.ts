import {HttpsError} from "firebase-functions/v2/https";
import {createHash} from "node:crypto";
import {validateId} from "../finance/finance.paths";

function invalid(): never {
  throw new HttpsError("invalid-argument", "Invalid product details.");
}

function requiredText(value: unknown, max: number): string {
  if (typeof value !== "string") return invalid();
  const result = value.trim();
  if (!result || result.length > max) return invalid();
  return result;
}

function nonNegativeInteger(value: unknown): number {
  if (typeof value !== "number" ||
      !Number.isSafeInteger(value) || value < 0) return invalid();
  return value;
}

export function normalizeProduct(value: unknown) {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return invalid();
  }
  const data = value as Record<string, unknown>;
  const keys = ["name", "sku", "barcode", "categoryId",
    "purchasePriceMinor", "sellingPriceMinor", "lowStockThreshold"];
  if (Object.keys(data).some((key) => !keys.includes(key))) {
    return invalid();
  }
  const sku = requiredText(data.sku, 64).toUpperCase();
  if (!/^[A-Z0-9][A-Z0-9._-]{0,63}$/.test(sku)) return invalid();
  return {
    name: requiredText(data.name, 120),
    sku,
    barcode: data.barcode == null ? null : requiredText(data.barcode, 128),
    categoryId: data.categoryId == null ? null : validateId(data.categoryId),
    purchasePriceMinor: nonNegativeInteger(data.purchasePriceMinor),
    sellingPriceMinor: nonNegativeInteger(data.sellingPriceMinor),
    lowStockThreshold: nonNegativeInteger(data.lowStockThreshold),
  };
}

export function inventoryKey(value: unknown): string {
  return createHash("sha256").update(JSON.stringify(value)).digest("hex");
}
