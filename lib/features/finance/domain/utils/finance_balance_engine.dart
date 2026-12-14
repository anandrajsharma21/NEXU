import '../enums/transaction_type.dart';
import 'money_utils.dart';

class FinanceBalanceResult {
  final int sourceBalanceMinor;
  final int? destinationBalanceMinor;

  const FinanceBalanceResult({
    required this.sourceBalanceMinor,
    this.destinationBalanceMinor,
  });
}

abstract final class FinanceBalanceEngine {
  static FinanceBalanceResult calculate({
    required TransactionType type,
    required int amountMinor,
    required int sourceBalanceMinor,
    int? destinationBalanceMinor,
    bool allowNegativeBalance = false,
  }) {
    if (!MoneyUtils.isValidAmount(amountMinor)) {
      throw ArgumentError('Invalid transaction amount');
    }

    _validateBalance(sourceBalanceMinor);

    if (destinationBalanceMinor != null) {
      _validateBalance(destinationBalanceMinor);
    }

    switch (type) {
      case TransactionType.income:
        final updated = sourceBalanceMinor + amountMinor;

        _validateBalance(updated);

        return FinanceBalanceResult(sourceBalanceMinor: updated);

      case TransactionType.expense:
        final updated = sourceBalanceMinor - amountMinor;

        _validateDebit(updated, allowNegativeBalance);

        return FinanceBalanceResult(sourceBalanceMinor: updated);

      case TransactionType.transfer:
        if (destinationBalanceMinor == null) {
          throw ArgumentError('Destination balance is required');
        }

        final updatedSource = sourceBalanceMinor - amountMinor;

        final updatedDestination = destinationBalanceMinor + amountMinor;

        _validateDebit(updatedSource, allowNegativeBalance);

        _validateBalance(updatedDestination);

        return FinanceBalanceResult(
          sourceBalanceMinor: updatedSource,
          destinationBalanceMinor: updatedDestination,
        );
    }
  }

  static void _validateDebit(int balance, bool allowNegativeBalance) {
    _validateBalance(balance);

    if (!allowNegativeBalance && balance < 0) {
      throw StateError('Insufficient account balance');
    }
  }

  static void _validateBalance(int balance) {
    if (balance.abs() > MoneyUtils.maxMinorUnits) {
      throw StateError('Account balance exceeds supported limits');
    }
  }
}
