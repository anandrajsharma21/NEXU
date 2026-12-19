import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/invoices/domain/gst_input_credit.dart';
import 'package:nexu/features/invoices/domain/gst_portal_request.dart';
import 'package:nexu/features/invoices/domain/gst_return_review.dart';
import 'package:nexu/features/invoices/presentation/gst_input_credit_dialog.dart';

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

  test('both portal exports reject inconsistent original invoice amounts', () {
    final invoice = {
      'status': 'issued',
      'invoiceNumber': 'T/2026/00000001',
      'issuedAt': DateTime.utc(2026, 12, 14).millisecondsSinceEpoch,
      'sellerName': 'Legal supplier',
      'buyerName': 'Registered buyer',
      'totalMinor': 11800,
      'taxMinor': 1800,
      'gst': document,
      'lines': [
        {'quantity': 2, 'unitPriceMinor': 5500, 'discountMinor': 1000},
      ],
    };
    for (final standalone in [false, true]) {
      Map<String, Object?> prepare(Map snapshot) => gstPortalRequest(
        snapshot,
        seller: (locality: 'Thane', pin: 400601),
        buyer: (locality: 'Mumbai', pin: 400001),
        road: (distance: 30, vehicle: 'MH01AB1234', overDimensional: false),
        standaloneEway: standalone,
      );
      expect(prepare(invoice), isNotEmpty);
      for (final snapshot in [
        {...invoice, 'totalMinor': 11801},
        {...invoice, 'taxMinor': 1801},
        {
          ...invoice,
          'gst': {...document, 'cgstMinor': 901},
        },
        {
          ...invoice,
          'lines': [
            {'quantity': 2, 'unitPriceMinor': 5500, 'discountMinor': 999},
          ],
        },
        {
          ...invoice,
          'gst': {
            ...document,
            'cgstMinor': 0,
            'localMinor': 0,
            'igstMinor': 1800,
            'lines': [
              {...line, 'cgstMinor': 0, 'localMinor': 0, 'igstMinor': 1800},
            ],
          },
        },
      ]) {
        expect(() => prepare(snapshot), throwsFormatException);
      }
    }
  });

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
    expect(statement.bills.single['billDate'], '2026-12-13');
    expect(inputCreditReviewSummary(statement), {
      InputCreditFollowUp.purchaseComparisonPending: 1,
    });
    final local = inputCreditReviewCsv(statement);
    expect(local, contains('"Purchase comparison pending"'));
    expect(local, isNot(contains('Purchase not matched')));
    expect(local, contains('"0.00","9.00","9.00","0.00"'));
    expect(() => inputCreditReviewCsv(statement, []), throwsStateError);
    final csv = inputCreditReviewCsv(statement, [
      {
        'status': 'amounts-match',
        'ledgerTotalMinor': 11800,
        'ledgerTaxMinor': 1800,
      },
    ]);
    expect(csv, contains('Verify date and tax heads'));
    expect(
      csv,
      contains('Verify the supplier invoice date and statutory eligibility'),
    );
    expect(
      csv,
      contains(
        '"Portal IGST (INR)","Portal CGST (INR)","Portal SGST/UTGST (INR)","Portal Cess (INR)"',
      ),
    );
    expect(csv, contains('"0.00","9.00","9.00","0.00"'));
    expect(csv, contains('"Sections outside this B2B review","cdnr"'));
    final mismatch = inputCreditReviewCsv(statement, [
      {
        'status': 'amounts-match',
        'billDateMatch': 'mismatch',
        'ledgerBillDate': '2026-12-12',
      },
    ]);
    expect(mismatch, contains('"2026-12-12","Dates differ"'));
    expect(mismatch, contains('Reconcile the supplier invoice date'));
  });

  test('GSTR-2B review flags blocked, reverse-charge and unresolved bills', () {
    final statement = readGstr2b(
      jsonEncode({
        'gstin': '27AAPFU0939F1ZV',
        'rtnprd': '122026',
        'docdata': {
          'b2b': [
            {
              'ctin': '27AAACR5055K1Z7',
              'inv': [
                for (final (number, available, reverse, reason) in [
                  ('A-1', ' n ', 'N', 'Time limit'),
                  ('A-2', 'Y', 'y', ''),
                  ('A-3', 'Y', 'N', ''),
                  ('A-4', '', 'N', ''),
                ])
                  {
                    'inum': number,
                    'dt': '13-12-2026',
                    'val': 118,
                    'itcavl': available,
                    'rev': reverse,
                    'rsn': reason,
                    'cgst': 9,
                    'sgst': 9,
                  },
              ],
            },
          ],
        },
      }),
    );
    final comparisons = [
      {'status': 'amounts-match'},
      {'status': 'amounts-match'},
      {'status': 'return-review'},
      {'status': 'amounts-match'},
    ];
    final csv = inputCreditReviewCsv(statement, comparisons);
    final rows = csv.split('\r\n');
    expect(rows[1], contains('"N","Time limit","N"'));
    expect(rows[1], contains('GST Portal marks credit unavailable'));
    expect(rows[2], contains('Confirm reverse-charge tax payment'));
    expect(rows[3], contains('Review supplier return and credit note'));
    expect(rows[4], contains('Review statement availability'));
    expect(inputCreditReviewSummary(statement, comparisons), {
      InputCreditFollowUp.unavailable: 1,
      InputCreditFollowUp.reverseCharge: 1,
      InputCreditFollowUp.supplierReturn: 1,
      InputCreditFollowUp.incomplete: 1,
    });
    expect(inputCreditReviewSummary(statement), {
      InputCreditFollowUp.unavailable: 1,
      InputCreditFollowUp.reverseCharge: 1,
      InputCreditFollowUp.purchaseComparisonPending: 1,
      InputCreditFollowUp.incomplete: 1,
    });
  });

  test('preserves individual tax heads across multiple items', () {
    InputCreditStatement statement(List<Map> items) => readGstr2b(
      jsonEncode({
        'gstin': '27AAPFU0939F1ZV',
        'rtnprd': '122026',
        'docdata': {
          'b2b': [
            {
              'ctin': '27AAACR5055K1Z7',
              'inv': [
                {
                  'inum': 'A-2',
                  'dt': '13-12-2026',
                  'val': 130,
                  'items': items,
                  'itcavl': 'Y',
                  'rev': 'N',
                },
              ],
            },
          ],
        },
      }),
    );
    final imported = statement([
      {'camt': 4.25, 'samt': 4.25, 'csamt': 0.5},
      {'camt': 4.75, 'samt': 4.75, 'csamt': 0.5},
    ]);
    expect(imported.bills.single['taxMinor'], 1900);
    expect(imported.bills.single['taxHeads'], {
      'igst': 0,
      'cgst': 900,
      'sgst': 900,
      'cess': 100,
    });
    expect(
      () => statement([
        {'unknown': 18},
      ]),
      throwsFormatException,
    );
    expect(
      () => statement([
        {'iamt': 200},
      ]),
      throwsFormatException,
    );
    expect(
      inputCreditReviewSummary(imported, [
        {'status': 'amounts-match', 'billDateMatch': 'match'},
      ]),
      {InputCreditFollowUp.verifyEligibility: 1},
    );
  });

  testWidgets(
    'review actions remain reachable across phone and desktop widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final statement = (
        gstin: '27AAPFU0939F1ZV',
        period: '122026',
        bills: <Map<String, Object?>>[{}],
        otherSections: ['cdnr', 'b2ba'],
      );
      for (final dark in [false, true]) {
        for (final width in [
          320.0,
          360.0,
          390.0,
          768.0,
          1024.0,
          1280.0,
          1920.0,
        ]) {
          tester.view.physicalSize = Size(width, 600);
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? ThemeData.dark() : ThemeData.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: GstInputCreditDialog(
                statement: statement,
                summary: const {InputCreditFollowUp.missingDate: 1},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Save review CSV').hitTestable(), findsOneWidget);
          expect(find.text('Close').hitTestable(), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Width $width, dark $dark',
          );
        }
      }
    },
  );
}
