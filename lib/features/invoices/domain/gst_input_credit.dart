import 'dart:convert';

import 'gst_register_csv.dart';

typedef InputCreditStatement = ({
  String gstin,
  String period,
  List<Map<String, Object?>> bills,
  List<String> otherSections,
});

InputCreditStatement readGstr2b(String json) {
  final root = jsonDecode(json);
  if (root is! Map) throw const FormatException('Invalid GSTR-2B file.');
  final statement = root['data'] is Map ? root['data'] as Map : root;
  final gstin = statement['gstin'] ?? root['gstin'];
  final period = statement['rtnprd'] ?? statement['fp'] ?? root['fp'];
  final documents = statement['docdata'];
  final gstinPattern = RegExp(r'^[0-9A-Z]{15}$');
  if (gstin is! String ||
      !gstinPattern.hasMatch(gstin) ||
      period is! String ||
      !RegExp(r'^(0[1-9]|1[0-2])\d{4}$').hasMatch(period) ||
      documents is! Map ||
      (documents['b2b'] != null && documents['b2b'] is! List)) {
    throw const FormatException(
      'Choose a GSTR-2B JSON downloaded from GST Portal.',
    );
  }
  final bills = <Map<String, Object?>>[];
  final identities = <(String, String)>{};

  int minor(Object? value) {
    if (value is! num ||
        !value.isFinite ||
        value < 0 ||
        value > 90071992547409) {
      throw const FormatException('The statement has an invalid bill amount.');
    }
    return (value * 100).round();
  }

  for (final supplier in (documents['b2b'] as List? ?? const [])) {
    if (supplier is! Map ||
        supplier['ctin'] is! String ||
        !gstinPattern.hasMatch(supplier['ctin'] as String) ||
        supplier['inv'] is! List) {
      throw const FormatException('The B2B supplier records are invalid.');
    }
    for (final invoice in supplier['inv'] as List) {
      if (invoice is! Map ||
          invoice['inum'] is! String ||
          (invoice['inum'] as String).trim().isEmpty ||
          invoice['dt'] is! String) {
        throw const FormatException(
          'The B2B statement contains an incomplete bill.',
        );
      }
      final supplierGstin = supplier['ctin'] as String;
      final number = (invoice['inum'] as String).trim();
      if (!identities.add((supplierGstin, number.toUpperCase()))) {
        throw const FormatException(
          'The statement repeats a supplier bill number.',
        );
      }
      final total = minor(invoice['val']);
      const heads = ['igst', 'cgst', 'sgst', 'cess'];
      int tax;
      if (heads.any(invoice.containsKey)) {
        tax = heads.fold(0, (sum, key) => sum + minor(invoice[key] ?? 0));
      } else if (invoice['items'] case final List items when items.isNotEmpty) {
        tax = 0;
        for (final item in items) {
          if (item is! Map) {
            throw const FormatException('Invalid B2B tax item.');
          }
          for (final key in ['iamt', 'camt', 'samt', 'csamt']) {
            tax += minor(item[key] ?? 0);
          }
        }
      } else {
        throw const FormatException('A B2B bill is missing its tax breakdown.');
      }
      if (tax > total) {
        throw const FormatException('The statement has an invalid tax total.');
      }
      bills.add({
        'supplierGstin': supplierGstin,
        'number': number,
        'date': invoice['dt'],
        'totalMinor': total,
        'taxMinor': tax,
        'portalAvailability': _statementText(invoice['itcavl']).toUpperCase(),
        'portalReason': _statementText(invoice['rsn']),
        'reverseCharge': _statementText(invoice['rev']).toUpperCase(),
      });
    }
  }
  final otherSections = [
    for (final entry in documents.entries)
      if (entry.key != 'b2b' &&
          entry.value is List &&
          (entry.value as List).isNotEmpty)
        entry.key.toString(),
  ];
  return (
    gstin: gstin,
    period: period,
    bills: bills,
    otherSections: otherSections,
  );
}

String _statementText(Object? value) => value is String ? value.trim() : '';

String _creditFollowUp(Map bill, Map match) => switch ((
  bill['portalAvailability'],
  bill['reverseCharge'],
  match['status'],
)) {
  ('N', _, _) => 'Exclude from claim. GST Portal marks credit unavailable',
  (_, 'Y', _) => 'Review separately. Confirm reverse-charge tax payment',
  (_, _, 'return-review') => 'Review supplier return and credit note',
  (_, _, 'amounts-differ') => 'Reconcile purchase and statement amounts',
  (_, _, 'unmatched') => 'Locate the purchase before considering credit',
  ('Y', 'N', 'amounts-match') =>
    'Confirm statutory eligibility before claiming',
  _ => 'Review statement availability and reverse-charge details',
};

String inputCreditReviewCsv(InputCreditStatement statement, List<Map> matches) {
  if (statement.bills.length != matches.length) {
    throw StateError('The purchase review is incomplete.');
  }
  String amount(Object? minor) =>
      minor == null ? '' : gstRupees((minor as num).toInt());
  return gstCsvRows([
    [
      'GSTIN',
      'GSTR-2B period',
      'Supplier GSTIN',
      'Bill number',
      'Portal bill date',
      'Portal total (INR)',
      'Portal tax (INR)',
      'Portal availability',
      'Portal reason',
      'Reverse charge',
      'Purchase total (INR)',
      'Purchase tax (INR)',
      'Purchase returns (INR)',
      'Review result',
      'ITC follow-up',
    ],
    for (var index = 0; index < matches.length; index++)
      [
        statement.gstin,
        statement.period,
        statement.bills[index]['supplierGstin'],
        statement.bills[index]['number'],
        statement.bills[index]['date'],
        amount(statement.bills[index]['totalMinor']),
        amount(statement.bills[index]['taxMinor']),
        statement.bills[index]['portalAvailability'],
        statement.bills[index]['portalReason'],
        statement.bills[index]['reverseCharge'],
        amount(matches[index]['ledgerTotalMinor']),
        amount(matches[index]['ledgerTaxMinor']),
        amount(matches[index]['returnedMinor']),
        switch (matches[index]['status']) {
          'amounts-match' => 'Amounts agree. Verify date and tax heads',
          'amounts-differ' => 'Amounts differ',
          'return-review' => 'Review supplier return and credit note',
          _ => 'Purchase not matched',
        },
        _creditFollowUp(statement.bills[index], matches[index]),
      ],
    if (statement.otherSections.isNotEmpty)
      ['Sections outside this B2B review', ...statement.otherSections],
  ]);
}
