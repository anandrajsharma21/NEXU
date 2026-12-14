enum TransactionStatus {
  pending,
  completed,
  cancelled,
  reversed;

  String get label {
    switch (this) {
      case TransactionStatus.pending:
        return 'Pending';
      case TransactionStatus.completed:
        return 'Completed';
      case TransactionStatus.cancelled:
        return 'Cancelled';
      case TransactionStatus.reversed:
        return 'Reversed';
    }
  }

  bool get affectsBalance => this == TransactionStatus.completed;

  static TransactionStatus fromValue(String value) {
    return TransactionStatus.values.byName(value);
  }
}
