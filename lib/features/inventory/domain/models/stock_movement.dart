enum StockMovementType { stockIn, stockOut }

/// Immutable record of a confirmed stock movement.
class StockMovement {
  StockMovement({
    required this.id,
    required this.organizationId,
    required this.productId,
    required this.type,
    required this.quantity,
    required this.balanceBefore,
    required this.balanceAfter,
    required this.createdBy,
    required this.createdAt,
    required this.reason,
  }) {
    const max = 9007199254740991;
    if ([id, organizationId, productId, createdBy, reason]
        .any((value) => value.trim().isEmpty)) {
      throw ArgumentError('Movement identity and reason are required.');
    }
    if (quantity <= 0 ||
        quantity > max ||
        balanceBefore < 0 ||
        balanceBefore > max ||
        balanceAfter < 0 ||
        balanceAfter > max) {
      throw ArgumentError('Invalid stock quantity or balance.');
    }
    final expected = type == StockMovementType.stockIn
        ? balanceBefore + quantity
        : balanceBefore - quantity;
    if (expected != balanceAfter) {
      throw ArgumentError('Stock movement balances do not reconcile.');
    }
  }

  final String id;
  final String organizationId;
  final String productId;
  final StockMovementType type;
  final int quantity;
  final int balanceBefore;
  final int balanceAfter;
  final String createdBy;
  final DateTime createdAt;
  final String reason;
}
