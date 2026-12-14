import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/finance/domain/utils/journal_statements.dart';

void main() {
  test('profit and equity reconcile after operating losses and reversals', () {
    final report = JournalStatements([
      {'type': 'Asset', 'debitMinor': 15000, 'creditMinor': 3000},
      {'type': 'Liability', 'debitMinor': 0, 'creditMinor': 4000},
      {'type': 'Equity', 'debitMinor': 0, 'creditMinor': 10000},
      {'type': 'Revenue', 'debitMinor': 1000, 'creditMinor': 2000},
      {'type': 'Expense', 'debitMinor': 4000, 'creditMinor': 1000},
    ]);
    expect(report.assets, report.liabilities + report.equity);
    expect(JournalStatements.format(report.profit), '-INR 20.00');
  });
}
