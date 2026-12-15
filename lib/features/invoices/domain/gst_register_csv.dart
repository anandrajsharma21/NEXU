import '../../../core/utils/india_business_time.dart';

String gstCsvRows(Iterable<List<Object?>> rows) {
  String cell(Object? value) {
    final text = value?.toString() ?? '';
    final safe = value is String && RegExp(r'^\s*[=+\-@]').hasMatch(text)
        ? "'$text"
        : text;
    return '"${safe.replaceAll('"', '""')}"';
  }

  return rows.map((row) => row.map(cell).join(',')).join('\r\n');
}

String gstRupees(int minor) {
  final absolute = minor.abs();
  final digits =
      '${absolute ~/ 100}.${(absolute % 100).toString().padLeft(2, '0')}';
  return minor < 0 ? '-$digits' : digits;
}

String gstRegisterCsv(Iterable<Map> documents) {
  String amount(Object? value) => gstRupees((value as num).toInt());

  final rows = <List<Object?>>[
    [
      'Document type',
      'Number',
      'Date (IST)',
      'Original invoice',
      'Supplier GSTIN',
      'Buyer GSTIN',
      'Place of supply code',
      'HSN',
      'UQC',
      'Quantity',
      'GST rate (%)',
      'Taxable value (INR)',
      'CGST (INR)',
      'SGST (INR)',
      'UTGST (INR)',
      'IGST (INR)',
      'Total (INR)',
    ],
    for (final document in documents)
      for (final line in (document['lines'] as List).cast<Map>())
        [
          document['type'],
          document['number'],
          IndiaBusinessTime.calendarTime(
            DateTime.fromMillisecondsSinceEpoch(
              (document['date'] as num).toInt(),
              isUtc: true,
            ),
          ).toIso8601String().substring(0, 10),
          document['originalNumber'],
          document['sellerGstin'],
          document['buyerGstin'],
          document['stateCode'],
          line['hsn'],
          line['unit'],
          line['quantity'],
          (line['rate'] as num) / 100,
          amount(line['taxableMinor']),
          amount(line['cgstMinor']),
          amount(document['localTax'] == 'SGST' ? line['localMinor'] : 0),
          amount(document['localTax'] == 'UTGST' ? line['localMinor'] : 0),
          amount(line['igstMinor']),
          amount(line['totalMinor']),
        ],
  ];
  return gstCsvRows(rows);
}
