import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/features/finance/data/constants/finance_firestore_paths.dart';
import 'package:nexu/features/finance/data/models/financial_account.dart';
import 'package:nexu/features/finance/data/models/financial_transaction.dart';
import 'package:nexu/features/finance/data/models/transaction_category.dart';
import 'package:nexu/features/finance/domain/enums/financial_account_type.dart';
import 'package:nexu/features/finance/domain/enums/transaction_type.dart';
import 'package:nexu/features/finance/domain/enums/transaction_status.dart';
import 'package:nexu/features/finance/domain/utils/money_utils.dart';

void main() {
  final now = DateTime.utc(2026, 12, 7);

  FinancialTransaction makeTransaction({
    TransactionType type = TransactionType.expense,
    int amount = 50000,
    String? destination,
  }) {
    return FinancialTransaction(
      id: 'txn_001',
      organizationId: 'org_001',
      accountId: 'account_001',
      destinationAccountId: destination,
      type: type,
      amountMinor: amount,
      title: 'Test transaction',
      transactionDate: now,
      createdBy: 'user_001',
      createdAt: now,
      updatedAt: now,
    );
  }

  group('MoneyUtils', () {
    test('converts rupees to paise', () {
      expect(MoneyUtils.fromMajorUnits('100.50'), 10050);
    });

    test('converts paise to rupees', () {
      expect(MoneyUtils.toMajorUnits(10050), 100.50);
    });

    test('preserves decimal precision', () {
      expect(MoneyUtils.fromMajorUnits('0.29'), 29);
    });

    test('supports negative balances', () {
      expect(MoneyUtils.fromMajorUnits('-500.25'), -50025);
    });

    test('rejects invalid monetary input', () {
      expect(() => MoneyUtils.fromMajorUnits('abc'), throwsFormatException);
    });

    test('rejects excessive decimal places', () {
      expect(() => MoneyUtils.fromMajorUnits('1.999'), throwsFormatException);
    });

    test('rejects zero transaction amount', () {
      expect(MoneyUtils.isValidAmount(0), isFalse);
    });

    test('rejects negative transaction amount', () {
      expect(MoneyUtils.isValidAmount(-100), isFalse);
    });

    test('supports zero-decimal currencies', () {
      expect(MoneyUtils.fromMajorUnits('100', currency: 'JPY'), 100);
    });
  });

  group('FinancialAccount', () {
    final account = FinancialAccount(
      id: 'account_001',
      organizationId: 'org_001',
      name: 'Business Bank',
      type: FinancialAccountType.bank,
      openingBalanceMinor: 5000000,
      currentBalanceMinor: 5000000,
      createdBy: 'user_001',
      createdAt: now,
      updatedAt: now,
    );

    test('account is active by default', () {
      expect(account.isActive, isTrue);
    });

    test('serializes account correctly', () {
      expect(account.toMap()['type'], 'bank');
      expect(account.toMap()['currentBalanceMinor'], 5000000);
    });

    test('deserializes account correctly', () {
      final restored = FinancialAccount.fromMap(account.id, account.toMap());

      expect(restored.id, account.id);
      expect(restored.name, account.name);
      expect(restored.currentBalanceMinor, account.currentBalanceMinor);
    });

    test('copyWith preserves financial balance', () {
      final updated = account.copyWith(name: 'Updated Bank');

      expect(updated.name, 'Updated Bank');
      expect(updated.currentBalanceMinor, account.currentBalanceMinor);
    });

    test('supports account archiving', () {
      final archived = account.copyWith(isArchived: true);

      expect(archived.isActive, isFalse);
    });

    test('credit card is a liability account', () {
      expect(FinancialAccountType.creditCard.isLiability, isTrue);
    });

    test('new account initializes opening balance', () {
      final created = FinancialAccount.create(
        id: 'new_account',
        organizationId: 'org_001',
        name: 'Cash',
        type: FinancialAccountType.cash,
        createdBy: 'user_001',
        openingBalanceMinor: 10000,
      );

      expect(created.currentBalanceMinor, 10000);
    });
  });

  group('FinancialTransaction', () {
    test('income has positive signed amount', () {
      final transaction = makeTransaction(type: TransactionType.income);

      expect(transaction.signedAmountMinor, 50000);
    });

    test('expense has negative signed amount', () {
      expect(makeTransaction().signedAmountMinor, -50000);
    });

    test('transfer does not count as income or expense', () {
      final transaction = makeTransaction(
        type: TransactionType.transfer,
        destination: 'account_002',
      );

      expect(transaction.signedAmountMinor, 0);
    });

    test('rejects zero amount', () {
      expect(() => makeTransaction(amount: 0).validate(), throwsArgumentError);
    });

    test('rejects negative amount', () {
      expect(
        () => makeTransaction(amount: -500).validate(),
        throwsArgumentError,
      );
    });

    test('rejects transfer without destination', () {
      expect(
        () => makeTransaction(type: TransactionType.transfer).validate(),
        throwsArgumentError,
      );
    });

    test('rejects transfer to same account', () {
      expect(
        () => makeTransaction(
          type: TransactionType.transfer,
          destination: 'account_001',
        ).validate(),
        throwsArgumentError,
      );
    });

    test('accepts valid transfer', () {
      expect(
        () => makeTransaction(
          type: TransactionType.transfer,
          destination: 'account_002',
        ).validate(),
        returnsNormally,
      );
    });

    test('rejects destination on expense', () {
      expect(
        () => makeTransaction(destination: 'account_002').validate(),
        throwsArgumentError,
      );
    });

    test('serializes and deserializes transaction', () {
      final transaction = makeTransaction();

      final restored = FinancialTransaction.fromMap(
        transaction.id,
        transaction.toMap(),
      );

      expect(restored.id, transaction.id);
      expect(restored.type, transaction.type);
      expect(restored.amountMinor, transaction.amountMinor);
    });

    test('transaction defaults to pending', () {
      expect(makeTransaction().status, TransactionStatus.pending);
    });

    test('only completed status affects balance', () {
      expect(TransactionStatus.completed.affectsBalance, isTrue);

      expect(TransactionStatus.pending.affectsBalance, isFalse);
    });
  });

  group('TransactionCategory', () {
    test('serializes and deserializes category', () {
      final category = TransactionCategory(
        id: 'cat_001',
        organizationId: 'org_001',
        name: 'Sales',
        type: TransactionType.income,
        createdAt: now,
        updatedAt: now,
      );

      final restored = TransactionCategory.fromMap(
        category.id,
        category.toMap(),
      );

      expect(restored.name, 'Sales');
      expect(restored.type, TransactionType.income);
    });

    test('rejects transfer category', () {
      final category = TransactionCategory(
        id: 'cat_002',
        organizationId: 'org_001',
        name: 'Transfer',
        type: TransactionType.transfer,
        createdAt: now,
        updatedAt: now,
      );

      expect(category.validate, throwsArgumentError);
    });
  });

  group('FinanceFirestorePaths', () {
    test('generates accounts collection path', () {
      expect(
        FinanceFirestorePaths.accounts('org_001'),
        'organizations/org_001/financialAccounts',
      );
    });

    test('generates account document path', () {
      expect(
        FinanceFirestorePaths.account('org_001', 'acc_001'),
        'organizations/org_001/financialAccounts/acc_001',
      );
    });

    test('generates transaction document path', () {
      expect(
        FinanceFirestorePaths.transaction('org_001', 'txn_001'),
        'organizations/org_001/financialTransactions/txn_001',
      );
    });

    test('generates categories collection path', () {
      expect(
        FinanceFirestorePaths.categories('org_001'),
        'organizations/org_001/transactionCategories',
      );
    });

    test('rejects empty organization ID', () {
      expect(() => FinanceFirestorePaths.accounts(''), throwsArgumentError);
    });

    test('rejects invalid document ID', () {
      expect(
        () => FinanceFirestorePaths.account('org_001', 'invalid/id'),
        throwsArgumentError,
      );
    });
  });
}
