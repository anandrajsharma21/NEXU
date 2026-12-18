import 'gst_register_csv.dart';

const _hsnUnits = {
  'BAG': 'BAG-BAGS',
  'BOX': 'BOX-BOX',
  'BTL': 'BTL-BOTTLES',
  'CMS': 'CMS-CENTIMETERS',
  'CTN': 'CTN-CARTONS',
  'GMS': 'GMS-GRAMMES',
  'KGS': 'KGS-KILOGRAMS',
  'LTR': 'LTR-LITRES',
  'MLT': 'MLT-MILILITRE',
  'MTR': 'MTR-METERS',
  'NOS': 'NOS-NUMBERS',
  'OTH': 'OTH-OTHERS',
  'PAC': 'PAC-PACKS',
  'PCS': 'PCS-PIECES',
  'PRS': 'PRS-PAIRS',
  'ROL': 'ROL-ROLLS',
  'SET': 'SET-SETS',
};

String _requiredRegistration(String gstin) {
  final registration = gstin.trim().toUpperCase();
  if (!RegExp(r'^[0-9A-Z]{15}$').hasMatch(registration)) {
    throw const FormatException('Set the supplier GSTIN in Business Profile.');
  }
  return registration;
}

String gstHsnOfflineCsv(
  Iterable<Map> documents, {
  required String gstin,
  required bool registered,
}) {
  final registration = _requiredRegistration(gstin);
  final groups = <(String, String, int), List<int>>{};
  for (final document in documents) {
    if (document['sellerGstin'] != registration ||
        (document['buyerGstin'] != null) != registered) {
      continue;
    }
    final sign = switch (document['type']) {
      'Invoice' => 1,
      'Credit note' => -1,
      _ => throw const FormatException('Check the outward GST document type.'),
    };
    final lines = document['lines'];
    if (lines is! List || lines.isEmpty) {
      throw const FormatException('Check the outward GST line items.');
    }
    for (final line in lines) {
      if (line is! Map) {
        throw const FormatException('Check the outward GST line items.');
      }
      final hsn = line['hsn'];
      final unit = _hsnUnits[line['unit']];
      final rate = line['rate'];
      if (hsn is! String ||
          !RegExp(r'^(\d{4}|\d{6}|\d{8})$').hasMatch(hsn) ||
          unit == null ||
          rate is! int ||
          rate <= 0) {
        throw const FormatException(
          'Check the HSN, unit and rate on GST lines.',
        );
      }
      final totals = groups.putIfAbsent((
        hsn,
        unit,
        rate,
      ), () => List.filled(6, 0));
      final values = [
        line['quantity'],
        line['totalMinor'],
        line['taxableMinor'],
        line['igstMinor'],
        line['cgstMinor'],
        line['localMinor'],
      ];
      for (var index = 0; index < values.length; index++) {
        final value = values[index];
        if (value is! int || value < 0) {
          throw const FormatException('Check the GST quantities and amounts.');
        }
        totals[index] += sign * value;
      }
    }
  }
  if (groups.isEmpty) {
    throw const FormatException('No HSN records for this GSTIN and period.');
  }
  const header =
      'HSN,Description,UQC,Total Quantity,Total Value,Taxable Value,'
      'Integrated Tax Amount,Central Tax Amount,State/UT Tax Amount,Cess Amount,Rate';
  return '$header\r\n${gstCsvRows([
    for (final entry in groups.entries) [entry.key.$1, '', entry.key.$2, entry.value.first, for (final minor in entry.value.skip(1)) minor / 100, '0.00', entry.key.$3 / 100],
  ])}';
}

/// Exports only the domestic GST tax invoices and credit notes on record.
String gstIssuedDocumentsOfflineCsv(Iterable<Map> documents, String gstin) {
  final registration = _requiredRegistration(gstin);
  final series = <(String, String), Set<int>>{};
  final pattern = RegExp(r'^(T|CN)/(\d{4})/(\d{8})$');
  for (final document in documents) {
    if (document['sellerGstin'] != registration) continue;
    final number = document['number'];
    final parts = number is String ? pattern.firstMatch(number) : null;
    final expected = switch (document['type']) {
      'Invoice' => 'T',
      'Credit note' => 'CN',
      _ => null,
    };
    if (parts == null || parts[1] != expected) {
      throw const FormatException('Check the GST document numbering.');
    }
    final nature = expected == 'T'
        ? 'Invoices for outward supply'
        : 'Credit Note';
    final prefix = '${parts[1]}/${parts[2]}/';
    final sequence = int.parse(parts[3]!);
    if (sequence == 0 ||
        !series.putIfAbsent((nature, prefix), () => {}).add(sequence)) {
      throw const FormatException(
        'Check for duplicate or invalid GST numbers.',
      );
    }
  }
  if (series.isEmpty) {
    throw const FormatException('No issued GST documents for this period.');
  }

  final rows = <List<Object?>>[];
  for (final entry in series.entries) {
    final numbers = entry.value.toList()..sort();
    var first = numbers.first;
    var last = first;
    void addRange() => rows.add([
      entry.key.$1,
      entry.key.$2 + first.toString().padLeft(8, '0'),
      entry.key.$2 + last.toString().padLeft(8, '0'),
      last - first + 1,
      0,
    ]);
    for (final sequence in numbers.skip(1)) {
      if (sequence != last + 1) {
        addRange();
        first = sequence;
      }
      last = sequence;
    }
    addRange();
  }
  const header =
      'Nature of Document,Sr. No. From,Sr. No. To,Total Number,Cancelled';
  return '$header\r\n${gstCsvRows(rows)}';
}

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
