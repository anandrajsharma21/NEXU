enum FinancialAccountType {
  cash,
  bank,
  upi,
  wallet,
  creditCard,
  other;

  String get label {
    switch (this) {
      case FinancialAccountType.cash:
        return 'Cash';
      case FinancialAccountType.bank:
        return 'Bank Account';
      case FinancialAccountType.upi:
        return 'UPI';
      case FinancialAccountType.wallet:
        return 'Digital Wallet';
      case FinancialAccountType.creditCard:
        return 'Credit Card';
      case FinancialAccountType.other:
        return 'Other';
    }
  }

  bool get isLiability => this == FinancialAccountType.creditCard;

  static FinancialAccountType fromValue(String value) {
    return FinancialAccountType.values.byName(value);
  }
}
