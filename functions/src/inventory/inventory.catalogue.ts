// Explicit allowlist: never spread a private product into a shared document.
export function catalogueProduct(product: Record<string, unknown>) {
  return {
    organizationId: product.organizationId,
    name: product.name,
    sku: product.sku,
    barcode: product.barcode ?? null,
    categoryId: product.categoryId ?? null,
    sellingPriceMinor: product.sellingPriceMinor,
    stockQuantity: product.stockQuantity,
    lowStockThreshold: product.lowStockThreshold,
    isArchived: product.isArchived,
    version: product.version,
    schemaVersion: 1,
  };
}
