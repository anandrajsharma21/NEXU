import '../../../core/utils/india_business_time.dart';
import 'gst_register_csv.dart';

enum Gstr1Section { b2b, b2cl, cdnr }

final gstr1B2clThresholdChange = DateTime(2024, 8);

const _places = {
  '01': 'Jammu & Kashmir',
  '02': 'Himachal Pradesh',
  '03': 'Punjab',
  '04': 'Chandigarh',
  '05': 'Uttarakhand',
  '06': 'Haryana',
  '07': 'Delhi',
  '08': 'Rajasthan',
  '09': 'Uttar Pradesh',
  '10': 'Bihar',
  '11': 'Sikkim',
  '12': 'Arunachal Pradesh',
  '13': 'Nagaland',
  '14': 'Manipur',
  '15': 'Mizoram',
  '16': 'Tripura',
  '17': 'Meghalaya',
  '18': 'Assam',
  '19': 'West Bengal',
  '20': 'Jharkhand',
  '21': 'Odisha',
  '22': 'Chhattisgarh',
  '23': 'Madhya Pradesh',
  '24': 'Gujarat',
  '26': 'Dadra & Nagar Haveli & Daman & Diu',
  '27': 'Maharashtra',
  '29': 'Karnataka',
  '30': 'Goa',
  '31': 'Lakshdweep',
  '32': 'Kerala',
  '33': 'Tamil Nadu',
  '34': 'Puducherry',
  '35': 'Andaman & Nicobar Islands',
  '36': 'Telangana',
  '37': 'Andhra Pradesh',
  '38': 'Ladakh',
};

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Matches the GST Returns Offline Tool's regular B2B, B2CL and CDNR templates.
String gstr1OfflineCsv(
  Iterable<Map> documents, {
  required String gstin,
  required Gstr1Section section,
  DateTime? periodEnd,
}) {
  final registration = gstin.trim().toUpperCase();
  final gstinPattern = RegExp(r'^[0-9A-Z]{15}$');
  if (!gstinPattern.hasMatch(registration)) {
    throw const FormatException('Set the supplier GSTIN in Business Profile.');
  }
  final credit = section == Gstr1Section.cdnr;
  final largeConsumer = section == Gstr1Section.b2cl;
  if (largeConsumer && periodEnd == null) {
    throw const FormatException('Choose the GSTR-1 reporting period.');
  }
  final largeConsumerThreshold =
      periodEnd != null && periodEnd.isBefore(gstr1B2clThresholdChange)
      ? 25000000
      : 10000000;
  final rows = <List<Object?>>[
    switch (section) {
      Gstr1Section.cdnr => [
        'GSTIN/UIN of Recipient',
        'Receiver Name',
        'Note Number',
        'Note Date',
        'Note Type',
        'Place Of Supply',
        'Reverse Charge',
        'Note Supply Type',
        'Note Value',
        'Applicable % of Tax Rate',
        'Rate',
        'Taxable Value',
        'Cess Amount',
      ],
      Gstr1Section.b2b => [
        'GSTIN/UIN of Recipient',
        'Receiver Name',
        'Invoice Number',
        'Invoice date',
        'Invoice Value',
        'Place Of Supply',
        'Reverse Charge',
        'Applicable % of Tax Rate',
        'Invoice Type',
        'E-Commerce GSTIN',
        'Rate',
        'Taxable Value',
        'Cess Amount',
      ],
      Gstr1Section.b2cl => [
        'Invoice Number',
        'Invoice date',
        'Invoice Value',
        'Place Of Supply',
        'Applicable % of Tax Rate',
        'Rate',
        'Taxable Value',
        'Cess Amount',
        'E-Commerce GSTIN',
      ],
    },
  ];
  final numbers = <String>{};
  for (final document in documents) {
    final recipient = document['buyerGstin'];
    if (document['sellerGstin'] != registration ||
        document['type'] != (credit ? 'Credit note' : 'Invoice') ||
        (largeConsumer ? recipient != null : recipient == null)) {
      continue;
    }
    final number = document['number'];
    final state = document['stateCode'];
    final place = _places[state];
    final millis = document['date'];
    final lines = document['lines'];
    if ((!largeConsumer &&
            (recipient is! String || !gstinPattern.hasMatch(recipient))) ||
        number is! String ||
        !RegExp(r'^[0-9A-Z/-]{1,16}$').hasMatch(number) ||
        place == null ||
        millis is! int ||
        lines is! List ||
        lines.isEmpty) {
      throw const FormatException(
        'Check the GST details in the outward register.',
      );
    }
    if (largeConsumer && state == registration.substring(0, 2)) continue;
    final day = IndiaBusinessTime.calendarTime(
      DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
    );
    final year = (day.year % 100).toString().padLeft(2, '0');
    final date = '${day.day}-${_months[day.month - 1]}-$year';
    final taxable = <int, int>{};
    var total = 0;
    for (final line in lines) {
      if (line is! Map ||
          line['rate'] is! int ||
          line['taxableMinor'] is! int ||
          line['totalMinor'] is! int) {
        throw const FormatException(
          'Check the GST amounts in the outward register.',
        );
      }
      final rate = line['rate'] as int;
      final net = line['taxableMinor'] as int;
      final gross = line['totalMinor'] as int;
      if (rate <= 0 || net < 0 || gross < net) {
        throw const FormatException(
          'Check the GST amounts in the outward register.',
        );
      }
      taxable.update(rate, (amount) => amount + net, ifAbsent: () => net);
      total += gross;
    }
    if (largeConsumer && total <= largeConsumerThreshold) continue;
    if (!numbers.add(number)) {
      throw const FormatException('Check for duplicate GST document numbers.');
    }
    final receiver = document['buyerName'] as String? ?? '';
    final value = gstRupees(total);
    final pos = '$state-$place';
    for (final entry in taxable.entries) {
      if (largeConsumer) {
        rows.add([
          number,
          date,
          value,
          pos,
          '',
          entry.key / 100,
          gstRupees(entry.value),
          '0.00',
          '',
        ]);
        continue;
      }
      rows.add([
        recipient,
        receiver,
        number,
        date,
        if (credit) ...[
          'C',
          pos,
          'N',
          'Regular B2B',
          value,
          '',
        ] else ...[
          value,
          pos,
          'N',
          '',
          'Regular',
          '',
        ],
        entry.key / 100,
        gstRupees(entry.value),
        '0.00',
      ]);
    }
  }
  if (rows.length == 1) {
    throw const FormatException(
      'No documents for this section and GSTIN in the selected period.',
    );
  }
  return '${rows.first.join(',')}\r\n${gstCsvRows(rows.skip(1))}';
}
