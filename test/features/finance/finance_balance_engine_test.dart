import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/features/finance/domain/enums/transaction_type.dart';
import 'package:nexu/features/finance/domain/utils/finance_balance_engine.dart';

void main() {
  group('FinanceBalanceEngine', () {
    test('income increases account balance', () {
      final result = FinanceBalanceEngine.calculate(
        type: TransactionType.income,
        amountMinor: 50000,
        sourceBalanceMinor: 100000,
      );

      expect(result.sourceBalanceMinor, 150000);
    });

    test('expense decreases account balance', () {
      final result = FinanceBalanceEngine.calculate(
        type: TransactionType.expense,
        amountMinor: 30000,
        sourceBalanceMinor: 100000,
      );

      expect(result.sourceBalanceMinor, 70000);
    });

    test('transfer updates both account balances', () {
      final result = FinanceBalanceEngine.calculate(
        type: TransactionType.transfer,
        amountMinor: 30000,
        sourceBalanceMinor: 100000,
        destinationBalanceMinor: 50000,
      );

      expect(result.sourceBalanceMinor, 70000);
      expect(result.destinationBalanceMinor, 80000);
    });

    test('transfer preserves total balance', () {
      final result = FinanceBalanceEngine.calculate(
        type: TransactionType.transfer,
        amountMinor: 30000,
        sourceBalanceMinor: 100000,
        destinationBalanceMinor: 50000,
      );

      expect(
        result.sourceBalanceMinor + result.destinationBalanceMinor!,
        150000,
      );
    });

    test('rejects insufficient balance', () {
      expect(
        () => FinanceBalanceEngine.calculate(
          type: TransactionType.expense,
          amountMinor: 200000,
          sourceBalanceMinor: 100000,
        ),
        throwsStateError,
      );
    });

    test('allows negative credit card balance', () {
      final result = FinanceBalanceEngine.calculate(
        type: TransactionType.expense,
        amountMinor: 200000,
        sourceBalanceMinor: 0,
        allowNegativeBalance: true,
      );

      expect(result.sourceBalanceMinor, -200000);
    });

    test('rejects transfer without destination', () {
      expect(
        () => FinanceBalanceEngine.calculate(
          type: TransactionType.transfer,
          amountMinor: 50000,
          sourceBalanceMinor: 100000,
        ),
        throwsArgumentError,
      );
    });

    test('rejects zero amount', () {
      expect(
        () => FinanceBalanceEngine.calculate(
          type: TransactionType.income,
          amountMinor: 0,
          sourceBalanceMinor: 100000,
        ),
        throwsArgumentError,
      );
    });

    test('rejects negative transaction amount', () {
      expect(
        () => FinanceBalanceEngine.calculate(
          type: TransactionType.expense,
          amountMinor: -500,
          sourceBalanceMinor: 100000,
        ),
        throwsArgumentError,
      );
    });

    test('rejects balance overflow', () {
      expect(
        () => FinanceBalanceEngine.calculate(
          type: TransactionType.income,
          amountMinor: 100,
          sourceBalanceMinor: 9007199254740991,
        ),
        throwsStateError,
      );
    });

    test('allows spending entire balance', () {
      final result = FinanceBalanceEngine.calculate(
        type: TransactionType.expense,
        amountMinor: 100000,
        sourceBalanceMinor: 100000,
      );

      expect(result.sourceBalanceMinor, 0);
    });

    test('income reduces credit card debt', () {
      final result = FinanceBalanceEngine.calculate(
        type: TransactionType.income,
        amountMinor: 50000,
        sourceBalanceMinor: -100000,
      );

      expect(result.sourceBalanceMinor, -50000);
    });
  });
}
