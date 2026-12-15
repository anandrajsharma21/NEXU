import '../../../core/utils/india_business_time.dart';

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
  final buyerGstin = gst['buyerGstin'] as String?;
  if (gst['deliveryAddress'] != gst['buyerAddress'] ||
      (buyerGstin != null &&
          !buyerGstin.startsWith(gst['stateCode'] as String))) {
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

  final documentNumber = invoice['invoiceNumber'] as String;
  if (!RegExp(r'^[A-Z1-9][A-Z0-9/\-]{0,15}$').hasMatch(documentNumber)) {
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
  final lines = (invoice['lines'] as List).cast<Map>();
  final taxLines = (gst['lines'] as List).cast<Map>();
  if (lines.isEmpty || taxLines.length != lines.length) {
    throw const FormatException(
      'The original GST line details are incomplete.',
    );
  }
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
    gst['supplierState'] as String,
  );
  final buyerDetails = party(
    'buyer',
    invoice['buyerName'],
    buyer,
    gst['stateCode'] as String,
  );
  if (standaloneEway) {
    if (road == null) {
      throw const FormatException('Enter road transport details.');
    }
    final fromState = int.parse(sellerDetails['Stcd'] as String);
    final toState = int.parse(buyerDetails['Stcd'] as String);
    final interstate = gst['interstate'] == true;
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
