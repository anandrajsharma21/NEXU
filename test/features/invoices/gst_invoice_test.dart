import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/invoices/domain/gst_register_csv.dart';
import 'package:nexu/features/invoices/domain/invoice_pdf.dart';
import 'package:nexu/features/invoices/presentation/gst_invoice_dialog.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('GST issue form fits in ${brightness.name} at ${scale}x', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const Scaffold(
              body: GstInvoiceDialog(
                defaults: {'sellerName': 'Workspace legal name'},
                invoice: {
                  'lines': [
                    {
                      'productName': 'Long product description with size and packaging details',
                    },
                  ],
                },
              ),
            ),
          ),
        );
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
          await tester.pumpAndSettle();
          expect(
            find.widgetWithText(TextButton, 'Back').hitTestable(),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull, reason: 'Width $width');
        }
        tester.view.physicalSize = const Size(320, 600);
        await tester.pumpAndSettle();
        expect(find.text('Workspace legal name'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).first, 'A' * 200);
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(TextButton, 'Back').hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  test(
    'GST tax invoice, linked credit note and outward register export',
    () async {
      final date = DateTime.utc(2026, 12, 14, 19).millisecondsSinceEpoch;
      final tax = {
        'hsn': '6109',
        'unit': 'PCS',
        'rate': 2500,
        'taxableMinor': 202,
        'taxMinor': 51,
        'cgstMinor': 25,
        'localMinor': 26,
        'igstMinor': 0,
        'totalMinor': 253,
        'quantity': 2,
      };
      final invoice = {
        'invoiceNumber': '2026/00000001',
        'status': 'issued',
        'issuedAt': date,
        'sellerName': 'Sample supplier',
        'buyerName': 'Buyer',
        'totalMinor': 253,
        'lines': [
          {
            'productName': 'Sample item',
            'quantity': 2,
            'totalMinor': 253,
            'unitPriceMinor': 101,
            'discountMinor': 0,
          },
        ],
        'gst': {
          ...tax,
          'lines': [tax],
          'sellerGstin': '27AAPFU0939F1ZV',
          'sellerAddress': 'Supplier address',
          'buyerAddress': 'Buyer address',
          'deliveryAddress': 'Delivery address',
          'placeOfSupply': 'Maharashtra',
          'stateCode': '27',
          'interstate': false,
          'localTax': 'SGST',
        },
      };
      final note = {
        'number': 'CN/2026/00000001',
        'issuedAt': date,
        'reason': 'Damaged',
        'productName': 'Sample item',
        'amountMinor': 253,
        'quantity': 2,
        'gst': tax,
      };
      expect(latin1.decode(await buildInvoicePdf(invoice)), startsWith('%PDF'));
      expect(
        latin1.decode(await buildInvoicePdf(invoice, creditNote: note)),
        startsWith('%PDF'),
      );
      final csv = gstRegisterCsv([
        {
          'type': 'Credit note',
          'number': note['number'],
          'date': date,
          'originalNumber': invoice['invoiceNumber'],
          'localTax': 'SGST',
          'stateCode': '27',
          'lines': [tax],
        },
      ]);
      expect(csv, contains('"2026-12-15","2026/00000001"'));
      expect(csv, contains('"2.02","0.25","0.26","0.00","0.00","2.53"'));
    },
  );
}
