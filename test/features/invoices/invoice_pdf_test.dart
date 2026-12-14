import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/invoices/domain/invoice_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('exports a multi-page issued invoice with all product lines', () async {
    final invoice = {
      'invoiceNumber': '2026/00000001',
      'status': 'issued',
      'issuedAt': DateTime.utc(2026, 12, 10).millisecondsSinceEpoch,
      'sellerName': 'Sample Business',
      'buyerName': 'Sample Customer',
      'reference': 'Order 41',
      'paymentTerms': 'Due in 14 days',
      'totalMinor': 12550,
      'taxMinor': 550,
      'lines': [
        for (var i = 1; i <= 50; i++)
          {
            'productName': 'Sample item $i',
            'quantity': 1,
            'unitPriceMinor': 240,
            'totalMinor': 251,
          },
      ],
    };
    final bytes = await buildInvoicePdf(invoice);
    final structure = latin1.decode(bytes);
    expect(structure, startsWith('%PDF-'));
    expect(
      RegExp(r'/Type\s*/Page\b').allMatches(structure).length,
      greaterThan(1),
    );
    if (Platform.environment['NEXU_RENDER_INVOICE_SAMPLE'] == '1') {
      await File('build/invoice-layout-sample.pdf').writeAsBytes(bytes);
    }
    await expectLater(
      buildInvoicePdf({...invoice, 'status': 'draft'}),
      throwsStateError,
    );
  });
}
