import {inventoryKey} from "../inventory/inventory.validation";

export function supplierBillKey(supplierId: string, reference: string): string {
  return inventoryKey([supplierId, reference.trim().toLowerCase()]);
}
