import 'gst_register_csv.dart';

/// Reconciles recorded domestic GST invoices and credit notes for GSTR-3B.
String gstr3bOutwardCsv(Iterable<Map> documents, {required String gstin}) {
  final registration = gstin.trim().toUpperCase();
  if (!RegExp(r'^\d{2}[0-9A-Z]{13}$').hasMatch(registration)) {
    throw const FormatException('Set the supplier GSTIN in Business Profile.');
  }
  final supplierState = registration.substring(0, 2);
  final totals = List.filled(5, 0);
  final unregisteredInterstate = <String, List<int>>{};
  final identifiers = <(String, String)>{};

  for (final document in documents) {
    if (document['sellerGstin'] != registration) continue;
    final type = document['type'];
    final number = document['number'];
    final state = document['stateCode'];
    final buyer = document['buyerGstin'];
    final lines = document['lines'];
    if ((type != 'Invoice' && type != 'Credit note') ||
        number is! String ||
        number.isEmpty ||
        !identifiers.add((type as String, number)) ||
        state is! String ||
        !RegExp(r'^\d{2}$').hasMatch(state) ||
        (buyer != null &&
            (buyer is! String ||
                !RegExp(r'^\d{2}[0-9A-Z]{13}$').hasMatch(buyer))) ||
        lines is! List ||
        lines.isEmpty) {
      throw const FormatException('Check the documents in the GST register.');
    }
    final sign = type == 'Credit note' ? -1 : 1;
    final interstate = state != supplierState;
    final localTax = document['localTax'];
    for (final line in lines) {
      if (line is! Map) {
        throw const FormatException('Check the amounts in the GST register.');
      }
      final amounts = [
        line['taxableMinor'],
        line['igstMinor'],
        line['cgstMinor'],
        line['localMinor'],
        line['totalMinor'],
      ];
      if (amounts.any((amount) => amount is! int || amount < 0)) {
        throw const FormatException('Check the amounts in the GST register.');
      }
      final [taxable, igst, cgst, local, gross] = amounts.cast<int>();
      if (taxable + igst + cgst + local != gross ||
          (interstate && (cgst != 0 || local != 0)) ||
          (!interstate &&
              (igst != 0 || (localTax != 'SGST' && localTax != 'UTGST')))) {
        throw const FormatException('Check the GST tax heads and totals.');
      }
      final values = [taxable, igst, cgst, local];
      for (var index = 0; index < values.length; index++) {
        totals[index] += sign * values[index];
      }
      if (interstate && buyer == null) {
        final place = unregisteredInterstate.putIfAbsent(state, () => [0, 0]);
        place[0] += sign * taxable;
        place[1] += sign * igst;
      }
    }
  }

  if (identifiers.isEmpty) {
    throw const FormatException('No outward GST documents for this GSTIN.');
  }
  final states = unregisteredInterstate.keys.toList()..sort();
  return gstCsvRows([
    [
      'GSTIN',
      'Return table',
      'Supply category',
      'Place of supply code',
      'Taxable value (INR)',
      'IGST (INR)',
      'CGST (INR)',
      'SGST/UTGST (INR)',
      'Cess (INR)',
    ],
    [
      registration,
      '3.1(a)',
      'Recorded domestic taxable outward supplies',
      '',
      for (final value in totals) value / 100,
    ],
    for (final state in states)
      [
        registration,
        '3.2',
        'Interstate unregistered supplies included in 3.1(a)',
        state,
        for (final value in unregisteredInterstate[state]!) value / 100,
        '',
        '',
        '',
      ],
  ]);
}
