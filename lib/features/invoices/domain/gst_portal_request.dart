import '../../../core/utils/india_business_time.dart';
import '../../finance/domain/utils/money_utils.dart';

typedef GstPostalDetails = ({String locality, int pin});
typedef GstRoadTransport = ({
  String vehicle,
  int distance,
  bool overDimensional,
});

Map<String, Object?> gstPortalRequest(
  Map invoice, {
  required GstPostalDetails seller,
  required GstPostalDetails buyer,
  GstRoadTransport? road,
  bool standaloneEway = false,
}) {
  final gst = invoice['gst'];
  if (invoice['status'] != 'issued' ||
      gst is! Map ||
      (!standaloneEway && gst['buyerGstin'] == null)) {
    throw const FormatException(
      'Choose an issued GST invoice for a registered buyer.',
    );
  }
  final buyerGstin = gst['buyerGstin'];
  final supplyState = gst['stateCode'];
  final supplierState = gst['supplierState'];
  final sellerGstin = gst['sellerGstin'];
  final gstinPattern = RegExp(r'^\d{2}[0-9A-Z]{13}$');
  if (supplierState is! String ||
      sellerGstin is! String ||
      !gstinPattern.hasMatch(sellerGstin) ||
      !sellerGstin.startsWith(supplierState) ||
      supplierState.length != 2 ||
      supplyState is! String ||
      !RegExp(r'^\d{2}$').hasMatch(supplyState) ||
      (buyerGstin != null &&
          (buyerGstin is! String || !gstinPattern.hasMatch(buyerGstin)))) {
    throw const FormatException(
      'Check the GST registrations and place of supply.',
    );
  }
  if (gst['deliveryAddress'] != gst['buyerAddress'] ||
      (buyerGstin is String && !buyerGstin.startsWith(supplyState))) {
    throw const FormatException(
      'This export requires the billing and delivery addresses in the same place of supply.',
    );
  }
  String requiredText(Object? value, int max, String label) {
    final text = value is String ? value.trim() : '';
    if (text.length < 2 || text.length > max) {
      throw FormatException('$label must have 2 to $max characters.');
    }
    return text;
  }

  Map<String, Object?> party(
    String side,
    Object? name,
    GstPostalDetails postal,
    String state,
  ) {
    if (postal.pin < 100000 || postal.pin > 999999) {
      throw FormatException('Enter a six-digit $side PIN code.');
    }
    return {
      'Gstin': gst['${side}Gstin'] ?? 'URP',
      'LglNm': requiredText(name, 100, 'Legal name'),
      'Addr1': requiredText(gst['${side}Address'], 100, 'Billing address'),
      'Loc': requiredText(postal.locality, 50, 'Locality'),
      'Pin': postal.pin,
      'Stcd': state,
    };
  }

  final documentNumber = invoice['invoiceNumber'];
  if (documentNumber is! String ||
      !RegExp(r'^[A-Z1-9][A-Z0-9/\-]{0,15}$').hasMatch(documentNumber)) {
    throw const FormatException(
      'The invoice number is outside the portal format.',
    );
  }
  final date = IndiaBusinessTime.calendarTime(
    DateTime.fromMillisecondsSinceEpoch(
      (invoice['issuedAt'] as num).toInt(),
      isUtc: true,
    ),
  ).toIso8601String().substring(0, 10).split('-').reversed.join('/');
  final snapshotLines = invoice['lines'];
  final snapshotTaxLines = gst['lines'];
  if (snapshotLines is! List ||
      snapshotTaxLines is! List ||
      snapshotLines.isEmpty ||
      snapshotTaxLines.length != snapshotLines.length ||
      snapshotLines.any((line) => line is! Map) ||
      snapshotTaxLines.any((line) => line is! Map)) {
    throw const FormatException(
      'The original GST line details are incomplete.',
    );
  }
  final lines = snapshotLines.cast<Map>();
  final taxLines = snapshotTaxLines.cast<Map>();
  final interstate = supplyState != supplierState;
  if (gst['interstate'] != null && gst['interstate'] != interstate) {
    throw const FormatException(
      'Check the place of supply on the GST invoice.',
    );
  }
  _checkSnapshotTotals(invoice, gst, lines, taxLines, interstate: interstate);
  double rupees(Object? minor) => (minor as num) / 100;
  final vehicle = road?.vehicle.trim().toUpperCase();
  if (road != null &&
      (!RegExp(r'^[A-Z0-9]{7,15}$').hasMatch(vehicle!) ||
          road.distance < 1 ||
          road.distance > 4000)) {
    throw const FormatException('Check the vehicle number and road distance.');
  }
  final sellerDetails = party(
    'seller',
    invoice['sellerName'],
    seller,
    supplierState,
  );
  final buyerDetails = party('buyer', invoice['buyerName'], buyer, supplyState);
  if (standaloneEway) {
    if (road == null) {
      throw const FormatException('Enter road transport details.');
    }
    final fromState = int.parse(sellerDetails['Stcd'] as String);
    final toState = int.parse(buyerDetails['Stcd'] as String);
    return {
      'supplyType': 'O',
      'subSupplyType': '1',
      'docType': 'INV',
      'docNo': documentNumber,
      'docDate': date,
      'transactionType': 1,
      'fromGstin': sellerDetails['Gstin'],
      'fromTrdName': sellerDetails['LglNm'],
      'fromAddr1': sellerDetails['Addr1'],
      'fromPlace': sellerDetails['Loc'],
      'fromPincode': sellerDetails['Pin'],
      'fromStateCode': fromState,
      'actFromStateCode': fromState,
      'toGstin': buyerDetails['Gstin'],
      'toTrdName': buyerDetails['LglNm'],
      'toAddr1': buyerDetails['Addr1'],
      'toPlace': buyerDetails['Loc'],
      'toPincode': buyerDetails['Pin'],
      'toStateCode': toState,
      'actToStateCode': toState,
      'totalValue': rupees(gst['taxableMinor']),
      'cgstValue': rupees(gst['cgstMinor']),
      'sgstValue': rupees(gst['localMinor']),
      'igstValue': rupees(gst['igstMinor']),
      'cessValue': 0,
      'totInvValue': rupees(invoice['totalMinor']),
      'transMode': '1',
      'transDistance': road.distance.toString(),
      'vehicleNo': vehicle,
      'vehicleType': road.overDimensional ? 'O' : 'R',
      'itemList': [
        for (var index = 0; index < lines.length; index++)
          {
            'hsnCode': int.parse(taxLines[index]['hsn'] as String),
            'quantity': lines[index]['quantity'],
            'qtyUnit': taxLines[index]['unit'],
            'taxableAmount': rupees(taxLines[index]['taxableMinor']),
            'cgstRate': interstate ? 0 : (taxLines[index]['rate'] as num) / 200,
            'sgstRate': interstate ? 0 : (taxLines[index]['rate'] as num) / 200,
            'igstRate': interstate ? (taxLines[index]['rate'] as num) / 100 : 0,
          },
      ],
    };
  }
  return {
    'Version': '1.1',
    'TranDtls': {'TaxSch': 'GST', 'SupTyp': 'B2B', 'RegRev': 'N'},
    'DocDtls': {'Typ': 'INV', 'No': documentNumber, 'Dt': date},
    'SellerDtls': sellerDetails,
    'BuyerDtls': {...buyerDetails, 'Pos': gst['stateCode']},
    'ItemList': [
      for (var index = 0; index < lines.length; index++)
        {
          'SlNo': '${index + 1}',
          'IsServc': 'N',
          'HsnCd': taxLines[index]['hsn'],
          'Qty': lines[index]['quantity'],
          'Unit': taxLines[index]['unit'],
          'UnitPrice': rupees(lines[index]['unitPriceMinor']),
          'TotAmt': rupees(
            (taxLines[index]['taxableMinor'] as num) +
                (lines[index]['discountMinor'] as num),
          ),
          'Discount': rupees(lines[index]['discountMinor']),
          'AssAmt': rupees(taxLines[index]['taxableMinor']),
          'GstRt': (taxLines[index]['rate'] as num) / 100,
          'IgstAmt': rupees(taxLines[index]['igstMinor']),
          'CgstAmt': rupees(taxLines[index]['cgstMinor']),
          'SgstAmt': rupees(taxLines[index]['localMinor']),
          'TotItemVal': rupees(taxLines[index]['totalMinor']),
        },
    ],
    'ValDtls': {
      'AssVal': rupees(gst['taxableMinor']),
      'IgstVal': rupees(gst['igstMinor']),
      'CgstVal': rupees(gst['cgstMinor']),
      'SgstVal': rupees(gst['localMinor']),
      'TotInvVal': rupees(invoice['totalMinor']),
    },
    if (road != null)
      'EwbDtls': {
        'TransMode': '1',
        'Distance': road.distance,
        'VehNo': vehicle,
        'VehType': road.overDimensional ? 'O' : 'R',
      },
  };
}

void _checkSnapshotTotals(
  Map invoice,
  Map gst,
  List<Map> lines,
  List<Map> taxLines, {
  required bool interstate,
}) {
  const error = FormatException(
    'The original invoice amounts or GST tax heads do not reconcile.',
  );
  BigInt amount(Object? value) {
    if (value is! int || value < 0 || value > MoneyUtils.maxMinorUnits) {
      throw error;
    }
    return BigInt.from(value);
  }

  final totals = {
    for (final key in [
      'taxableMinor',
      'cgstMinor',
      'localMinor',
      'igstMinor',
      'totalMinor',
    ])
      key: BigInt.zero,
  };
  for (final (index, tax) in taxLines.indexed) {
    final line = lines[index];
    final gross = amount(line['unitPriceMinor']) * amount(line['quantity']);
    final taxable = amount(tax['taxableMinor']);
    final cgst = amount(tax['cgstMinor']);
    final local = amount(tax['localMinor']);
    final igst = amount(tax['igstMinor']);
    if (line['quantity'] == 0 ||
        (tax['productId'] != null && tax['productId'] != line['productId']) ||
        taxable + amount(line['discountMinor']) != gross ||
        taxable + cgst + local + igst != amount(tax['totalMinor']) ||
        (interstate
            ? cgst != BigInt.zero || local != BigInt.zero
            : igst != BigInt.zero)) {
      throw error;
    }
    for (final key in totals.keys) {
      totals[key] = totals[key]! + amount(tax[key]);
    }
  }
  final taxTotal =
      totals['cgstMinor']! + totals['localMinor']! + totals['igstMinor']!;
  if (amount(invoice['totalMinor']) != totals['totalMinor'] ||
      (invoice['taxMinor'] != null &&
          amount(invoice['taxMinor']) != taxTotal) ||
      (gst['taxMinor'] != null && amount(gst['taxMinor']) != taxTotal) ||
      totals.entries.any((entry) => amount(gst[entry.key]) != entry.value)) {
    throw error;
  }
}
