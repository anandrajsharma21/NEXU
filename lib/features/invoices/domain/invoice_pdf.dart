import 'package:flutter/services.dart';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/india_business_time.dart';

Future<Uint8List> buildInvoiceCorrectionPdf(Map invoice, Map correction) async {
  if (invoice['status'] != 'issued') {
    throw StateError('An issued invoice is required.');
  }
  String date(String key, Map values) => IndiaBusinessTime.calendarTime(
    DateTime.fromMillisecondsSinceEpoch(
      (values[key] as num).toInt(),
      isUtc: true,
    ),
  ).toIso8601String().substring(0, 10);

  final number = invoice['invoiceNumber'] as String;
  final font = pw.Font.ttf(
    await rootBundle.load('assets/invoices/NotoSansDevanagari.ttf'),
  );
  final document = pw.Document(
    title: 'Commercial correction for $number',
    theme: pw.ThemeData.withFont(base: font, bold: font),
  );
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (_) => [
        pw.Text('Commercial correction', style: pw.TextStyle(fontSize: 22)),
        pw.SizedBox(height: 16),
        pw.Text("Original invoice $number issued ${date('issuedAt', invoice)}"),
        pw.Text(
          "Correction ${correction['revision']} recorded ${date('createdAt', correction)}",
        ),
        pw.Text("Supplier: ${invoice['sellerName']}"),
        pw.Text("Buyer: ${invoice['buyerName']}"),
        pw.SizedBox(height: 16),
        pw.Text("Customer reference: ${correction['reference']}"),
        pw.Text("Payment terms: ${correction['paymentTerms']}"),
        pw.Text("Reason: ${correction['reason']}"),
        pw.SizedBox(height: 16),
        pw.Text(
          'Use this addendum alongside the original invoice for the above commercial details.',
        ),
      ],
    ),
  );
  return document.save();
}

Future<Uint8List> buildInvoicePdf(Map invoice, {Map? creditNote}) async {
  if (invoice['status'] != 'issued') {
    throw StateError('An issued invoice is required.');
  }
  String money(Object? value) {
    final minor = (value as num).toInt();
    return '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';
  }

  final gst = invoice['gst'] as Map?;
  final creditTax = creditNote?['gst'] as Map?;
  final number =
      (creditNote ?? invoice)[creditNote == null ? 'invoiceNumber' : 'number']
          as String;
  final title = creditNote != null
      ? 'Credit note'
      : gst == null
      ? 'Invoice'
      : 'Tax invoice';
  final font = pw.Font.ttf(
    await rootBundle.load('assets/invoices/NotoSansDevanagari.ttf'),
  );
  final document = pw.Document(
    title: '$title $number',
    theme: pw.ThemeData.withFont(base: font, bold: font),
  );
  final date = IndiaBusinessTime.calendarTime(
    DateTime.fromMillisecondsSinceEpoch(
      ((creditNote ?? invoice)['issuedAt'] as num).toInt(),
      isUtc: true,
    ),
  ).toIso8601String().substring(0, 10);
  final invoiceDate = IndiaBusinessTime.calendarTime(
    DateTime.fromMillisecondsSinceEpoch(
      (invoice['issuedAt'] as num).toInt(),
      isUtc: true,
    ),
  ).toIso8601String().substring(0, 10);
  final gstLines = (gst?['lines'] as List?)?.cast<Map>();
  final lines = (invoice['lines'] as List).cast<Map>();
  final tax = creditNote == null ? gst : creditTax;
  String rate(num basisPoints) => '${basisPoints / 100}%';
  List<String> taxLines(Map item) =>
      item['igstMinor'] != 0 || gst?['interstate'] == true
      ? ['IGST ${rate(item['rate'] as num)}: ${money(item['igstMinor'])}']
      : [
          'CGST ${rate((item['rate'] as num) / 2)}: ${money(item['cgstMinor'])}',
          "${gst?['localTax']} ${rate((item['rate'] as num) / 2)}: "
              "${money(item['localMinor'])}",
        ];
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
        pw.Text('$title $number', style: pw.TextStyle(fontSize: 22)),
        pw.SizedBox(height: 8),
        pw.Text('Issued $date'),
        pw.Text('From: ${invoice['sellerName']}'),
        if (gst != null) ...[
          pw.Text("Supplier GSTIN: ${gst['sellerGstin']}"),
          pw.Text(gst['sellerAddress'] as String),
        ],
        pw.Text('Bill to: ${invoice['buyerName']}'),
        if (gst != null) ...[
          pw.Text("Buyer GSTIN: ${gst['buyerGstin'] ?? 'Unregistered'}"),
          pw.Text(gst['buyerAddress'] as String),
          pw.Text(
            "Place of supply: ${gst['placeOfSupply']} (${gst['stateCode']})",
          ),
          pw.Text("Deliver to: ${gst['deliveryAddress']}"),
          pw.Text('Reverse charge: No'),
        ],
        if (creditNote != null) ...[
          pw.Text(
            "Original invoice ${invoice['invoiceNumber']} ($invoiceDate)",
          ),
          pw.Text("Return reason: ${creditNote['reason']}"),
        ],
        if ((invoice['reference'] as String? ?? '').isNotEmpty)
          pw.Text('Customer reference: ${invoice['reference']}'),
        pw.SizedBox(height: 18),
        pw.TableHelper.fromTextArray(
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 5,
            vertical: 3,
          ),
          headers: creditNote != null
              ? ['Item', 'Qty', 'Tax (INR)', 'Credit (INR)']
              : gst == null
              ? ['Item', 'Qty', 'Unit price (INR)', 'Total (INR)']
              : ['Item', 'Qty', 'Price / tax (INR)', 'Total (INR)'],
          data: [
            if (creditNote != null)
              [
                "${creditNote['productName']}"
                    "${creditTax == null ? '' : '\nHSN ${creditTax['hsn']}'}",
                "${creditNote['quantity']} ${creditTax?['unit'] ?? ''}".trim(),
                creditTax == null ? '-' : taxLines(creditTax).join('\n'),
                money(creditNote['amountMinor']),
              ]
            else
              for (var index = 0; index < lines.length; index++)
                [
                  "${lines[index]['productName']}"
                      "${gstLines == null ? '' : '\nHSN ${gstLines[index]['hsn']}'}",
                  "${lines[index]['quantity']} ${gstLines?[index]['unit'] ?? ''}"
                      .trim(),
                  [
                    money(lines[index]['unitPriceMinor']),
                    if (gstLines != null) ...[
                      'Discount: ${money(lines[index]['discountMinor'])}',
                      'Taxable: ${money(gstLines[index]['taxableMinor'])}',
                      ...taxLines(gstLines[index]),
                    ],
                  ].join('\n'),
                  money(lines[index]['totalMinor']),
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
        if (tax != null) ...[
          pw.Text("Taxable value: INR ${money(tax['taxableMinor'])}"),
          if (gst?['interstate'] == true)
            pw.Text("IGST: INR ${money(tax['igstMinor'])}")
          else ...[
            pw.Text("CGST: INR ${money(tax['cgstMinor'])}"),
            pw.Text("${gst?['localTax']}: INR ${money(tax['localMinor'])}"),
          ],
        ] else if (creditNote == null)
          pw.Text('Included tax: INR ${money(invoice['taxMinor'])}'),
        pw.Text(
          creditNote == null
              ? 'Invoice total: INR ${money(invoice['totalMinor'])}'
              : 'Credit total: INR ${money(creditNote['amountMinor'])}',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        ),
        if (creditNote == null &&
            (invoice['paymentTerms'] as String? ?? '').isNotEmpty)
          pw.Text('Payment terms: ${invoice['paymentTerms']}'),
        if (tax != null) ...[
          pw.SizedBox(height: 25),
          pw.Text('Authorized signature: ____________________'),
        ],
      ],
    ),
  );
  return document.save();
}
