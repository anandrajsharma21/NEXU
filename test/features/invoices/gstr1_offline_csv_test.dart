import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/invoices/domain/gstr1_offline_csv.dart';

void main() {
  const seller = '27AAPFU0939F1ZV';
  const buyer = '27AAACR5055K1Z7';
  final invoice = {
    'type': 'Invoice',
    'number': 'T/2026/00000001',
    'sellerGstin': seller,
    'buyerGstin': buyer,
    'buyerName': 'Company, Ltd.',
    'stateCode': '27',
    'date': DateTime.utc(2026, 12, 14, 19).millisecondsSinceEpoch,
    'lines': [
      {'rate': 1800, 'taxableMinor': 10000, 'totalMinor': 11800},
      {'rate': 1800, 'taxableMinor': 5000, 'totalMinor': 5900},
      {'rate': 500, 'taxableMinor': 6000, 'totalMinor': 6300},
    ],
  };

  test('regular B2B uses the official template and combines repeated rates', () {
    final csv = gstr1OfflineCsv(
      [
        invoice,
        {...invoice, 'buyerGstin': null},
        {...invoice, 'sellerGstin': buyer},
        {...invoice, 'type': 'Credit note'},
      ],
      gstin: seller,
      section: Gstr1Section.b2b,
    );
    final lines = csv.split('\r\n');
    expect(lines, hasLength(3));
    expect(
      lines[0],
      'GSTIN/UIN of Recipient,Receiver Name,Invoice Number,Invoice date,Invoice Value,Place Of Supply,Reverse Charge,Applicable % of Tax Rate,Invoice Type,E-Commerce GSTIN,Rate,Taxable Value,Cess Amount',
    );
    expect(
      lines[1],
      '"$buyer","Company, Ltd.","T/2026/00000001","15-Dec-26","240.00","27-Maharashtra","N","","Regular","","18.0","150.00","0.00"',
    );
    expect(lines[2], endsWith('"5.0","60.00","0.00"'));
  });

  test('CDNR keeps issued credit amounts positive and supports legacy names', () {
    final csv = gstr1OfflineCsv(
      [
        invoice,
        {
          ...invoice,
          'type': 'Credit note',
          'buyerName': null,
          'number': 'CN/2026/00000001',
          'lines': [
            {'rate': 1800, 'taxableMinor': 5000, 'totalMinor': 5900},
          ],
        },
      ],
      gstin: seller,
      section: Gstr1Section.cdnr,
    );
    final lines = csv.split('\r\n');
    expect(lines, hasLength(2));
    expect(
      lines.first,
      'GSTIN/UIN of Recipient,Receiver Name,Note Number,Note Date,Note Type,Place Of Supply,Reverse Charge,Note Supply Type,Note Value,Applicable % of Tax Rate,Rate,Taxable Value,Cess Amount',
    );
    expect(
      lines.last,
      '"$buyer","","CN/2026/00000001","15-Dec-26","C","27-Maharashtra","N","Regular B2B","59.00","","18.0","50.00","0.00"',
    );
  });

  test('B2CL exports interstate consumer invoices above the period limit', () {
    Map<String, Object?> consumer(String number, int gross) => {
      ...invoice,
      'number': number,
      'buyerGstin': null,
      'stateCode': '29',
      'lines': [
        {'rate': 1800, 'taxableMinor': 9000000, 'totalMinor': gross},
      ],
    };

    final large = consumer('LARGE', 10000001);
    final csv = gstr1OfflineCsv(
      [
        large,
        consumer('AT-LIMIT', 10000000),
        {...large, 'stateCode': '27'},
        {...large, 'buyerGstin': buyer},
        {...large, 'type': 'Credit note'},
        {...large, 'sellerGstin': buyer},
      ],
      gstin: seller,
      section: Gstr1Section.b2cl,
      periodEnd: DateTime(2026, 12, 31),
    );

    expect(csv.split('\r\n'), [
      'Invoice Number,Invoice date,Invoice Value,Place Of Supply,Applicable % of Tax Rate,Rate,Taxable Value,Cess Amount,E-Commerce GSTIN',
      '"LARGE","15-Dec-26","100000.01","29-Karnataka","","18.0","90000.00","0.00",""',
    ]);
  });

  test('B2CL applies the July 2024 limit to older return periods', () {
    final oldInvoice = {
      ...invoice,
      'buyerGstin': null,
      'stateCode': '29',
      'date': DateTime.utc(2024, 7, 31).millisecondsSinceEpoch,
    };
    String export(int gross, DateTime periodEnd) => gstr1OfflineCsv(
      [
        {
          ...oldInvoice,
          'lines': [
            {'rate': 1800, 'taxableMinor': 9000000, 'totalMinor': gross},
          ],
        },
      ],
      gstin: seller,
      section: Gstr1Section.b2cl,
      periodEnd: periodEnd,
    );

    final july = DateTime(2024, 7, 31);
    expect(() => export(25000000, july), throwsFormatException);
    expect(export(25000001, july), contains('"250000.01"'));
    expect(export(10000001, DateTime(2024, 8, 31)), contains('"100000.01"'));
  });

  test('rejects duplicate records, invalid places and empty sections', () {
    String export(List<Map> documents) =>
        gstr1OfflineCsv(documents, gstin: seller, section: Gstr1Section.b2b);
    expect(() => export([invoice, invoice]), throwsFormatException);
    expect(
      () => export([
        {...invoice, 'stateCode': '00'},
      ]),
      throwsFormatException,
    );
    expect(() => export([]), throwsFormatException);
  });

  final consumer = {...invoice, 'buyerGstin': null};
  final period = DateTime(2026, 12, 31);
  final consumerCredit = {
    ...consumer,
    'type': 'Credit note',
    'number': 'CN-01',
    'stateCode': '29',
    'lines': [
      {'rate': 1800, 'taxableMinor': 5000, 'totalMinor': 5900},
    ],
    'originalInvoiceDate': DateTime.utc(2024, 7, 31).millisecondsSinceEpoch,
    'originalInvoiceTotalMinor': 15000000,
  };

  test(
    'B2CS nets consumer credits by place and rate, including negative totals',
    () {
      final csv = gstr1OfflineCsv(
        [
          consumer,
          consumerCredit,
          {...consumerCredit, 'number': 'CN-02', 'stateCode': '27'},
          {
            ...consumerCredit,
            'number': 'CN-03',
            'originalInvoiceTotalMinor': 25000001,
          },
          invoice,
        ],
        gstin: seller,
        section: Gstr1Section.b2cs,
        periodEnd: period,
      );
      expect(csv.split('\r\n'), [
        'Type,Place Of Supply,Rate,Applicable % of Tax Rate,Taxable Value,Cess Amount,E-Commerce GSTIN',
        '"OE","27-Maharashtra","18.0","","100.0","0.00",""',
        '"OE","27-Maharashtra","5.0","","60.0","0.00",""',
        '"OE","29-Karnataka","18.0","","-50.0","0.00",""',
      ]);
    },
  );

  test(
    'CDNUR uses the original invoice threshold and a positive credit value',
    () {
      final csv = gstr1OfflineCsv(
        [
          consumerCredit,
          {
            ...consumerCredit,
            'number': 'CN-02',
            'originalInvoiceDate': DateTime.utc(
              2024,
              7,
              31,
              18,
              30,
            ).millisecondsSinceEpoch,
          },
          {...consumerCredit, 'number': 'CN-03', 'stateCode': '27'},
        ],
        gstin: seller,
        section: Gstr1Section.cdnur,
      );
      expect(csv.split('\r\n'), [
        'UR Type,Note Number,Note Date,Note Type,Place Of Supply,Note Value,Applicable % of Tax Rate,Rate,Taxable Value,Cess Amount',
        '"B2CL","CN-02","15-Dec-26","C","29-Karnataka","59.00","","18.0","50.00","0.00"',
      ]);
    },
  );

  test('consumer sections reject unlinked interstate notes', () {
    for (final section in [Gstr1Section.b2cs, Gstr1Section.cdnur]) {
      expect(
        () => gstr1OfflineCsv(
          [
            {...consumerCredit, 'originalInvoiceDate': null},
          ],
          gstin: seller,
          section: section,
          periodEnd: period,
        ),
        throwsFormatException,
      );
    }
  });
}
