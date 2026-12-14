import 'package:flutter/services.dart';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/india_business_time.dart';

Future<Uint8List> buildInvoicePdf(Map invoice) async {
  if (invoice['status'] != 'issued') {
    throw StateError('An issued invoice is required.');
  }
  String money(Object? value) {
    final minor = (value as num).toInt();
    return '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';
  }

  final number = invoice['invoiceNumber'] as String;
  final font = pw.Font.ttf(
    await rootBundle.load('assets/invoices/NotoSansDevanagari.ttf'),
  );
  final document = pw.Document(
    title: 'Invoice $number',
    theme: pw.ThemeData.withFont(base: font, bold: font),
  );
  final date = IndiaBusinessTime.calendarTime(
    DateTime.fromMillisecondsSinceEpoch(
      (invoice['issuedAt'] as num).toInt(),
      isUtc: true,
    ),
  ).toIso8601String().substring(0, 10);
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          '$number   |   ${context.pageNumber} / ${context.pagesCount}',
        ),
      ),
      build: (context) => [
        pw.Text('Invoice $number', style: pw.TextStyle(fontSize: 22)),
        pw.SizedBox(height: 8),
        pw.Text('Issued $date'),
        pw.Text('From: ${invoice['sellerName']}'),
        pw.Text('Bill to: ${invoice['buyerName']}'),
        if ((invoice['reference'] as String? ?? '').isNotEmpty)
          pw.Text('Customer reference: ${invoice['reference']}'),
        pw.SizedBox(height: 18),
        pw.TableHelper.fromTextArray(
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          headers: ['Item', 'Qty', 'Unit price (INR)', 'Total (INR)'],
          data: [
            for (final line in (invoice['lines'] as List).cast<Map>())
              [
                line['productName'],
                line['quantity'],
                money(line['unitPriceMinor']),
                money(line['totalMinor']),
              ],
          ],
          columnWidths: {
            0: const pw.FlexColumnWidth(3),
            1: const pw.FlexColumnWidth(0.7),
            2: const pw.FlexColumnWidth(1.5),
            3: const pw.FlexColumnWidth(1.5),
          },
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          cellAlignment: pw.Alignment.centerRight,
          cellAlignments: {0: pw.Alignment.centerLeft},
        ),
        pw.SizedBox(height: 14),
        pw.Text('Included tax: INR ${money(invoice['taxMinor'])}'),
        pw.Text(
          'Invoice total: INR ${money(invoice['totalMinor'])}',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        ),
        if ((invoice['paymentTerms'] as String? ?? '').isNotEmpty)
          pw.Text('Payment terms: ${invoice['paymentTerms']}'),
      ],
    ),
  );
  return document.save();
}
