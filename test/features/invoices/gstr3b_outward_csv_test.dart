import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/invoices/domain/gstr3b_outward_csv.dart';

void main() {
  const gstin = '27AAPFU0939F1ZV';
  const registered = '29AAACR5055K1Z7';
  Map<String, Object?> document(
    String number, {
    String type = 'Invoice',
    String state = '29',
    String? buyer,
    int taxable = 10000,
    int igst = 1800,
    int cgst = 0,
    int local = 0,
  }) => {
    'sellerGstin': gstin,
    'number': number,
    'type': type,
    'stateCode': state,
    'buyerGstin': buyer,
    'localTax': 'SGST',
    'lines': [
      {
        'taxableMinor': taxable,
        'igstMinor': igst,
        'cgstMinor': cgst,
        'localMinor': local,
        'totalMinor': taxable + igst + cgst + local,
      },
    ],
  };

  test(
    'nets recorded GST by tax head and identifies the interstate subset',
    () {
      final csv = gstr3bOutwardCsv([
        document('1'),
        document('2', buyer: registered),
        document('3', state: '27', igst: 0, cgst: 900, local: 900),
        document(
          '4',
          state: '24',
          type: 'Credit note',
          taxable: 5000,
          igst: 900,
        ),
        {...document('5'), 'sellerGstin': registered},
      ], gstin: gstin);
      final rows = csv.split('\r\n');
      expect(rows, hasLength(4));
      expect(
        rows[1],
        contains(
          '"3.1(a)","Recorded domestic taxable outward supplies","","250.0","27.0","9.0","9.0","0.0"',
        ),
      );
      expect(
        rows[2],
        contains(
          '"3.2","Interstate unregistered supplies included in 3.1(a)","24","-50.0","-9.0"',
        ),
      );
      expect(rows[3], contains('"29","100.0","18.0"'));
    },
  );

  test('rejects duplicates and amounts assigned to incompatible tax heads', () {
    expect(
      () => gstr3bOutwardCsv([document('1'), document('1')], gstin: gstin),
      throwsFormatException,
    );
    expect(
      () => gstr3bOutwardCsv([document('1', cgst: 1)], gstin: gstin),
      throwsFormatException,
    );
    expect(() => gstr3bOutwardCsv([], gstin: gstin), throwsFormatException);
  });
}
