enum TransactionType {
  income,
  expense,
  transfer;

  String get label {
    switch (this) {
      case TransactionType.income:
        return 'Income';
      case TransactionType.expense:
        return 'Expense';
      case TransactionType.transfer:
        return 'Transfer';
    }
  }

  bool get isIncome => this == TransactionType.income;

  bool get isExpense => this == TransactionType.expense;

  bool get isTransfer => this == TransactionType.transfer;

  static TransactionType fromValue(String value) {
    return TransactionType.values.byName(value);
  }
}
