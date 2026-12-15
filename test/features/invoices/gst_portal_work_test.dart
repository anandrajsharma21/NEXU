import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/invoices/domain/gst_input_credit.dart';
import 'package:nexu/features/invoices/domain/gst_portal_request.dart';
import 'package:nexu/features/invoices/domain/gst_return_review.dart';

void main() {
  final line = {
    'hsn': '610910',
    'unit': 'NOS',
    'rate': 1800,
    'taxableMinor': 10000,
    'cgstMinor': 900,
    'localMinor': 900,
    'igstMinor': 0,
    'totalMinor': 11800,
  };
  final document = {
    'sellerGstin': '27AAPFU0939F1ZV',
    'buyerGstin': '27AAACR5055K1Z7',
    'stateCode': '27',
    'supplierState': '27',
    'localTax': 'SGST',
    'sellerAddress': 'Seller address',
    'buyerAddress': 'Buyer address',
    'deliveryAddress': 'Buyer address',
    ...line,
    'lines': [line],
  };

  test('outward review groups by GSTIN and nets credits in paise', () {
    final csv = gstReturnReviewCsv([
      {...document, 'type': 'Invoice'},
      {
        ...document,
        'type': 'Credit note',
        'lines': [
          {...line, 'taxableMinor': 5000, 'cgstMinor': 450, 'localMinor': 450},
        ],
      },
    ]);
    expect(csv, contains('"Net IGST (INR)"'));
    expect(csv, contains('"50.0","4.5","4.5","0.0","0.0"'));
  });

  test(
    'builds an IRP request from snapshot amounts with optional road details',
    () {
      final invoice = {
        'status': 'issued',
        'invoiceNumber': 'T/2026/00000001',
        'issuedAt': DateTime.utc(2026, 12, 14, 19).millisecondsSinceEpoch,
        'sellerName': 'Legal supplier',
        'buyerName': 'Registered buyer',
        'totalMinor': 11800,
        'gst': document,
        'lines': [
          {'quantity': 2, 'unitPriceMinor': 5500, 'discountMinor': 1000},
        ],
      };
      final result = gstPortalRequest(
        invoice,
        seller: (locality: 'Thane', pin: 400601),
        buyer: (locality: 'Mumbai', pin: 400001),
        road: (distance: 30, vehicle: 'MH01AB1234', overDimensional: false),
      );
      expect((result['DocDtls'] as Map)['Dt'], '15/12/2026');
      expect((result['ValDtls'] as Map)['TotInvVal'], 118);
      expect((result['ItemList'] as List).single['TotAmt'], 110);
      expect((result['EwbDtls'] as Map)['VehNo'], 'MH01AB1234');
      expect(result, isNot(contains('Irn')));
      final standalone = gstPortalRequest(
        {
          ...invoice,
          'gst': {...document, 'buyerGstin': null},
        },
        seller: (locality: 'Thane', pin: 400601),
        buyer: (locality: 'Mumbai', pin: 400001),
        road: (distance: 30, vehicle: 'MH01AB1234', overDimensional: false),
        standaloneEway: true,
      );
      expect(standalone['toGstin'], 'URP');
      expect(standalone['totalValue'], 100);
      expect(standalone['totInvValue'], 118);
      expect((standalone['itemList'] as List).single['sgstRate'], 9);
      expect(standalone, isNot(contains('ewayBillNo')));
    },
  );

  test('reads portal B2B data and exports amounts for human ITC review', () {
    final statement = readGstr2b(
      jsonEncode({
        'data': {
          'gstin': '27AAPFU0939F1ZV',
          'rtnprd': '122026',
          'docdata': {
            'b2b': [
              {
                'ctin': '27AAACR5055K1Z7',
                'inv': [
                  {
                    'inum': 'A-1',
                    'dt': '13-12-2026',
                    'val': 118,
                    'itcavl': 'Y',
                    'rev': 'N',
                    'cgst': 9,
                    'sgst': 9,
                  },
                ],
              },
            ],
            'cdnr': [{}],
          },
        },
      }),
    );
    expect(statement.bills.single['taxMinor'], 1800);
    final csv = inputCreditReviewCsv(statement, [
      {
        'status': 'amounts-match',
        'ledgerTotalMinor': 11800,
        'ledgerTaxMinor': 1800,
      },
    ]);
    expect(csv, contains('Verify date and tax heads'));
    expect(csv, contains('"Sections outside this B2B review","cdnr"'));
  });
}
