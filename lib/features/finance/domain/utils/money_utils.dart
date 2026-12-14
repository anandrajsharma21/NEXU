import 'package:intl/intl.dart';

abstract final class MoneyUtils {
  static const String defaultCurrency = 'INR';

  static const int maxMinorUnits = 9007199254740991;

  static int decimalDigits(String currency) {
    return NumberFormat.simpleCurrency(name: currency).decimalDigits ?? 2;
  }

  static int factor(String currency) {
    final digits = decimalDigits(currency);

    var result = 1;

    for (var i = 0; i < digits; i++) {
      result *= 10;
    }

    return result;
  }

  static int fromMajorUnits(
    String amount, {
    String currency = defaultCurrency,
  }) {
    final value = amount.trim();
    final digits = decimalDigits(currency);

    if (!RegExp(r'^-?\d+(\.\d+)?$').hasMatch(value)) {
      throw const FormatException('Invalid monetary amount');
    }

    final negative = value.startsWith('-');

    final unsigned = negative ? value.substring(1) : value;

    final parts = unsigned.split('.');

    final whole = int.parse(parts.first);

    final fraction = parts.length == 2 ? parts[1] : '';

    if (fraction.length > digits) {
      throw const FormatException('Too many decimal places');
    }

    final padded = fraction.padRight(digits, '0');

    final fractionalValue = padded.isEmpty ? 0 : int.parse(padded);

    final multiplier = factor(currency);

    if (whole > (maxMinorUnits - fractionalValue) ~/ multiplier) {
      throw const FormatException('Monetary amount is too large');
    }

    final result = whole * multiplier + fractionalValue;

    return negative ? -result : result;
  }

  static double toMajorUnits(int amount, {String currency = defaultCurrency}) {
    return amount / factor(currency);
  }

  static int? tryFromMajorUnits(String amount) {
    try {
      return fromMajorUnits(amount);
    } on FormatException {
      return null;
    }
  }

  static String rupeeInput(int minor) {
    return formatRupees(BigInt.from(minor), withSymbol: false);
  }

  static String formatRupees(BigInt minor, {bool withSymbol = true}) {
    final absolute = minor.abs();
    final hundred = BigInt.from(100);
    final sign = minor.isNegative ? '-' : '';
    final fraction = (absolute % hundred).toString().padLeft(2, '0');
    return '$sign${withSymbol ? '₹' : ''}${absolute ~/ hundred}.$fraction';
  }

  static String format(
    int amount, {
    String currency = defaultCurrency,
    String locale = 'en_IN',
  }) {
    final formatter = NumberFormat.simpleCurrency(
      name: currency,
      locale: locale,
    );
    final digits = formatter.decimalDigits ?? 2;
    final unit = factor(currency);
    final absolute = amount.abs();
    final integer = NumberFormat.decimalPattern(locale)
        .format(absolute ~/ unit);
    final zero = formatter.symbols.ZERO_DIGIT.codeUnitAt(0);

    String fractionalPart(int value) {
      if (digits == 0) return '';
      final ascii = value.toString().padLeft(digits, '0');
      final localized = String.fromCharCodes(
        ascii.codeUnits.map((digit) => digit - 0x30 + zero),
      );
      return '${formatter.symbols.DECIMAL_SEP}$localized';
    }

    // Reuse the currency pattern for the symbol and sign while keeping minor
    // units exact. Converting to a double can round off the last minor unit.
    final placeholder = String.fromCharCode(zero + 1) + fractionalPart(0);
    final exact = integer + fractionalPart(absolute % unit);
    return formatter
        .format(amount < 0 ? -1 : 1)
        .replaceFirst(placeholder, exact);
  }

  static bool isValidAmount(int amount) {
    return amount > 0 && amount <= maxMinorUnits;
  }
}
