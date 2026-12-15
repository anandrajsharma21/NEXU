import 'gst_register_csv.dart';

/// Summarizes recorded outward documents for review by registration and rate.
String gstReturnReviewCsv(Iterable<Map> documents) {
  final groups = <(String, String, String, String, String, int), List<int>>{};
  for (final document in documents) {
    final credit = document['type'] == 'Credit note';
    final seller = document['sellerGstin'] as String;
    final buyer = document['buyerGstin'] as String?;
    final state = document['stateCode'] as String;
    final category = buyer == null ? 'Unregistered buyer' : 'Registered buyer';
    for (final line in (document['lines'] as List).cast<Map>()) {
      final key = (
        seller,
        category,
        state,
        line['hsn'] as String,
        line['unit'] as String,
        (line['rate'] as num).toInt(),
      );
      final amounts = groups.putIfAbsent(key, () => List.filled(10, 0));
      final localTax = (line['localMinor'] as num).toInt();
      final values = [
        (line['taxableMinor'] as num).toInt(),
        (line['cgstMinor'] as num).toInt(),
        document['localTax'] == 'SGST' ? localTax : 0,
        document['localTax'] == 'UTGST' ? localTax : 0,
        (line['igstMinor'] as num).toInt(),
      ];
      final offset = credit ? 5 : 0;
      for (var index = 0; index < values.length; index++) {
        amounts[offset + index] += values[index];
      }
    }
  }
  const heads = ['Taxable value', 'CGST', 'SGST', 'UTGST', 'IGST'];
  return gstCsvRows([
    [
      'Supplier GSTIN',
      'Buyer classification',
      'Place of supply code',
      'HSN',
      'UQC',
      'GST rate (%)',
      for (final phase in ['Invoiced', 'Credited', 'Net'])
        for (final head in heads) '$phase $head (INR)',
    ],
    for (final entry in groups.entries)
      [
        entry.key.$1,
        entry.key.$2,
        entry.key.$3,
        entry.key.$4,
        entry.key.$5,
        entry.key.$6 / 100,
        for (final value in entry.value) value / 100,
        for (var index = 0; index < 5; index++)
          (entry.value[index] - entry.value[index + 5]) / 100,
      ],
  ]);
}
