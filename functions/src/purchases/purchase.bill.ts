import {inventoryKey} from "../inventory/inventory.validation";

export function supplierBillKey(supplierId: string, reference: string): string {
  return inventoryKey([supplierId, reference.trim().toLowerCase()]);
}

export function isSupplierBillDate(value: unknown): value is string {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return false;
  }
  const date = new Date(value);
  return Number.isFinite(date.getTime()) &&
    date.toISOString().slice(0, 10) === value;
}
