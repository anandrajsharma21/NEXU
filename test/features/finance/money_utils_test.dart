import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/finance/domain/utils/money_utils.dart';

void main() {
  test(
    'rupee edit values round-trip without rounding and reject extra precision',
    () {
      const amount = 9007199254740991;
      expect(
        MoneyUtils.tryFromMajorUnits(MoneyUtils.rupeeInput(amount)),
        amount,
      );
      expect(MoneyUtils.tryFromMajorUnits('12.05'), 1205);
      expect(MoneyUtils.tryFromMajorUnits('12.005'), isNull);
      expect(
        MoneyUtils.formatRupees(BigInt.parse('900719925474099123')),
        '₹9007199254740991.23',
      );
    },
  );
  test('formats exact minor units at the maximum ledger magnitude', () {
    expect(MoneyUtils.format(9007199254740990), endsWith('.90'));
    expect(MoneyUtils.format(-9007199254740991), startsWith('-'));
    expect(MoneyUtils.format(-9007199254740991), endsWith('.91'));
  });

  test('respects locale and currency decimal digits', () {
    expect(MoneyUtils.format(25, currency: 'JPY'), endsWith('25'));
    expect(
      MoneyUtils.format(105, currency: 'EUR', locale: 'fr_FR'),
      contains('1,05'),
    );
    expect(MoneyUtils.format(-5), contains('0.05'));
  });
}
