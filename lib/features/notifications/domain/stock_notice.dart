class StockNotice {
  const StockNotice({
    required this.id,
    required this.name,
    required this.quantity,
    required this.threshold,
    required this.version,
  });

  final String id;
  final String name;
  final int quantity;
  final int threshold;
  final int version;

  bool get outOfStock => quantity == 0;
  String get revision => '$version:$quantity:$threshold';

  static StockNotice? fromCatalogue(Map<String, dynamic> record) {
    final id = record['id'];
    final name = record['name'];
    final quantity = record['stockQuantity'];
    final threshold = record['lowStockThreshold'] ?? 0;
    final version = record['version'] ?? 0;
    if (record['isArchived'] == true ||
        id is! String ||
        id.isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        quantity is! int ||
        quantity < 0 ||
        threshold is! int ||
        threshold < 0 ||
        quantity > threshold ||
        version is! int) {
      return null;
    }
    return StockNotice(
      id: id,
      name: name,
      quantity: quantity,
      threshold: threshold,
      version: version,
    );
  }
}
