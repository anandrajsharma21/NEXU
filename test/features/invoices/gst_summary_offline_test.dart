import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/invoices/domain/gst_return_review.dart';

void main() {
  const seller = '27AAPFU0939F1ZV';
  final line = {
    'hsn': '610910',
    'unit': 'PCS',
    'rate': 1800,
    'quantity': 2,
    'totalMinor': 23600,
    'taxableMinor': 20000,
    'igstMinor': 0,
    'cgstMinor': 1800,
    'localMinor': 1800,
  };
  final invoice = {
    'sellerGstin': seller,
    'buyerGstin': '27AAACR5055K1Z7',
    'type': 'Invoice',
    'lines': [line],
  };

  test(
    'HSN template groups by code, unit and rate and nets related credits',
    () {
      final result = gstHsnOfflineCsv(
        [
          invoice,
          {
            ...invoice,
            'type': 'Credit note',
            'lines': [
              {
                ...line,
                'quantity': 1,
                'totalMinor': 11800,
                'taxableMinor': 10000,
                'cgstMinor': 900,
                'localMinor': 900,
              },
            ],
          },
          {...invoice, 'buyerGstin': null},
          {...invoice, 'sellerGstin': '27AAACR5055K1Z7'},
          {
            ...invoice,
            'lines': [
              {...line, 'unit': 'BOX', 'rate': 500},
            ],
          },
        ],
        gstin: seller,
        registered: true,
      );
      expect(result.split('\r\n'), [
        'HSN,Description,UQC,Total Quantity,Total Value,Taxable Value,Integrated Tax Amount,Central Tax Amount,State/UT Tax Amount,Cess Amount,Rate',
        '"610910","","PCS-PIECES","1","118.0","100.0","0.0","9.0","9.0","0.00","18.0"',
        '"610910","","BOX-BOX","2","236.0","200.0","0.0","18.0","18.0","0.00","5.0"',
      ]);
    },
  );

  test('consumer HSN exports negative totals and rejects malformed lines', () {
    final credit = {
      ...invoice,
      'buyerGstin': null,
      'type': 'Credit note',
      'lines': [
        {...line, 'igstMinor': 3600, 'cgstMinor': 0, 'localMinor': 0},
      ],
    };
    final result = gstHsnOfflineCsv(
      [invoice, credit],
      gstin: seller,
      registered: false,
    );
    expect(result, contains('"PCS-PIECES","-2","-236.0","-200.0","-36.0"'));
    expect(
      () => gstHsnOfflineCsv(
        [
          {
            ...credit,
            'lines': [
              {...line, 'unit': 'INVALID'},
            ],
          },
        ],
        gstin: seller,
        registered: false,
      ),
      throwsFormatException,
    );
  });

  test(
    'issued document export keeps gaps out of document and cancellation totals',
    () {
      final documents = [
        {...invoice, 'number': 'T/2026/00000001'},
        {...invoice, 'number': 'T/2026/00000002'},
        {...invoice, 'number': 'T/2026/00000004'},
        {
          ...invoice,
          'number': 'T/2026/00000003',
          'sellerGstin': '27AAACR5055K1Z7',
        },
        {...invoice, 'type': 'Credit note', 'number': 'CN/2026/00000001'},
      ];
      final csv = gstIssuedDocumentsOfflineCsv(documents, seller);
      expect(csv.split('\r\n'), [
        'Nature of Document,Sr. No. From,Sr. No. To,Total Number,Cancelled',
        '"Invoices for outward supply","T/2026/00000001","T/2026/00000002","2","0"',
        '"Invoices for outward supply","T/2026/00000004","T/2026/00000004","1","0"',
        '"Credit Note","CN/2026/00000001","CN/2026/00000001","1","0"',
      ]);
      expect(
        () => gstIssuedDocumentsOfflineCsv([
          ...documents,
          documents.first,
        ], seller),
        throwsFormatException,
      );
    },
  );
}
