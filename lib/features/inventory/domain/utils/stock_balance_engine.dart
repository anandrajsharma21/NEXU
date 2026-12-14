import '../models/stock_movement.dart';

abstract final class StockBalanceEngine {
  static const maxQuantity = 9007199254740991;

  static int calculate({
    required int currentQuantity,
    required int quantity,
    required StockMovementType type,
  }) {
    if (currentQuantity < 0 ||
        currentQuantity > maxQuantity ||
        quantity <= 0 ||
        quantity > maxQuantity) {
      throw ArgumentError('Invalid stock quantity.');
    }
    if (type == StockMovementType.stockOut) {
      if (quantity > currentQuantity) {
        throw StateError('Insufficient stock.');
      }
      return currentQuantity - quantity;
    }
    if (quantity > maxQuantity - currentQuantity) {
      throw StateError('Stock quantity exceeds the safe range.');
    }
    return currentQuantity + quantity;
  }
}
