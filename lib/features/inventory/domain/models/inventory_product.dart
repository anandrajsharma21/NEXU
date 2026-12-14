/// Inventory quantities are whole units in the initial inventory module.
/// Monetary values are stored in INR minor units (paise).
class InventoryProduct {
  InventoryProduct({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.sku,
    required this.purchasePriceMinor,
    required this.sellingPriceMinor,
    this.categoryId,
    this.barcode,
    this.stockQuantity = 0,
    this.lowStockThreshold = 0,
    this.isArchived = false,
  }) {
    if (id.trim().isEmpty ||
        organizationId.trim().isEmpty ||
        name.trim().isEmpty ||
        sku.trim().isEmpty) {
      throw ArgumentError('Product identity, name and SKU are required.');
    }
    if (purchasePriceMinor < 0 ||
        sellingPriceMinor < 0 ||
        stockQuantity < 0 ||
        lowStockThreshold < 0 ||
        purchasePriceMinor > maxSafeInteger ||
        sellingPriceMinor > maxSafeInteger ||
        stockQuantity > maxSafeInteger ||
        lowStockThreshold > maxSafeInteger) {
      throw ArgumentError('Inventory values must be non-negative safe integers.');
    }
    if (stockQuantity != 0 &&
        purchasePriceMinor > maxSafeInteger ~/ stockQuantity) {
      throw ArgumentError('Inventory cost estimate exceeds the safe range.');
    }
  }

  static const maxSafeInteger = 9007199254740991;

  final String id;
  final String organizationId;
  final String name;
  final String sku;
  final String? categoryId;
  final String? barcode;
  final int purchasePriceMinor;
  final int sellingPriceMinor;
  final int stockQuantity;
  final int lowStockThreshold;
  final bool isArchived;

  bool get isLowStock => !isArchived && stockQuantity <= lowStockThreshold;

  /// Current purchase-price estimate, not an accounting cost-flow valuation.
  int get estimatedStockCostMinor => purchasePriceMinor * stockQuantity;
}
