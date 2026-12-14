class JournalStatements {
  JournalStatements(List<Map> accounts) {
    for (final account in accounts) {
      final debit = BigInt.from(account['debitMinor'] as num);
      final credit = BigInt.from(account['creditMinor'] as num);
      final net = debit - credit;
      switch (account['type']) {
        case 'Asset':
          assets += net;
        case 'Liability':
          liabilities -= net;
        case 'Equity':
          contributedEquity -= net;
        case 'Revenue':
          revenue -= net;
        case 'Expense':
          expense += net;
        default:
          throw StateError('Unknown ledger account type.');
      }
    }
  }

  BigInt assets = BigInt.zero;
  BigInt liabilities = BigInt.zero;
  BigInt contributedEquity = BigInt.zero;
  BigInt revenue = BigInt.zero;
  BigInt expense = BigInt.zero;

  BigInt get profit => revenue - expense;
  BigInt get equity => contributedEquity + profit;

  static String format(BigInt minor) {
    final units = minor.abs();
    final hundred = BigInt.from(100);
    return '${minor.isNegative ? '-' : ''}INR ${units ~/ hundred}.${(units % hundred).toString().padLeft(2, '0')}';
  }
}
