class BusinessValidators {
  const BusinessValidators._();

  static String? businessName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Enter your business name.';
    }

    if (name.length < 2) {
      return 'Business name is too short.';
    }

    if (name.length > 100) {
      return 'Maximum 100 characters allowed.';
    }

    return null;
  }

  static String? legalName(String? value) {
    if ((value?.trim().length ?? 0) > 200) {
      return 'Maximum 200 characters allowed.';
    }

    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) return null;

    final pattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

    if (email.length > 320 || !pattern.hasMatch(email)) {
      return 'Enter a valid email address.';
    }

    return null;
  }

  static String? phone(String? value) {
    final phone = value?.trim() ?? '';

    if (phone.isEmpty) return null;

    final normalized = phone.replaceAll(RegExp(r'[\s()-]'), '');

    if (phone.length > 30 ||
        !RegExp(r'^\+?[0-9]{7,15}$').hasMatch(normalized)) {
      return 'Enter a valid phone number.';
    }

    return null;
  }

  static String? address(String? value) {
    if ((value?.trim().length ?? 0) > 1000) {
      return 'Maximum 1000 characters allowed.';
    }

    return null;
  }

  static String? gstin(String? value) {
    final gstin = value?.trim().toUpperCase() ?? '';

    if (gstin.isEmpty) return null;

    final pattern = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');

    if (!pattern.hasMatch(gstin)) {
      return 'Enter a valid 15-character GSTIN.';
    }

    return null;
  }
}
