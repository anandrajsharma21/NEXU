import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/inventory/domain/models/stock_movement.dart';
import 'package:nexu/features/inventory/domain/utils/stock_balance_engine.dart';

void main() {
  int calculate(int current, int quantity, StockMovementType type) =>
      StockBalanceEngine.calculate(
        currentQuantity: current,
        quantity: quantity,
        type: type,
      );

  test('stock in increases balance', () {
    expect(calculate(10, 5, StockMovementType.stockIn), 15);
  });
  test('stock out decreases balance', () {
    expect(calculate(10, 4, StockMovementType.stockOut), 6);
  });
  test('stock out can reach zero', () {
    expect(calculate(10, 10, StockMovementType.stockOut), 0);
  });
  test('insufficient stock is rejected', () {
    expect(() => calculate(2, 3, StockMovementType.stockOut), throwsStateError);
  });
  test('zero movement is rejected', () {
    expect(() => calculate(2, 0, StockMovementType.stockIn), throwsArgumentError);
  });
  test('negative movement is rejected', () {
    expect(() => calculate(2, -1, StockMovementType.stockIn), throwsArgumentError);
  });
  test('negative starting balance is rejected', () {
    expect(() => calculate(-1, 1, StockMovementType.stockIn), throwsArgumentError);
  });
  test('overflow is rejected', () {
    expect(
      () => calculate(StockBalanceEngine.maxQuantity, 1, StockMovementType.stockIn),
      throwsStateError,
    );
  });
}
