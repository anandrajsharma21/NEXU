class AuthUser {
  final String uid;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final bool emailVerified;
  final bool hasPasswordProvider;
  final DateTime? createdAt;
  final DateTime? lastSignInAt;

  const AuthUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.photoUrl,
    required this.emailVerified,
    this.hasPasswordProvider = false,
    this.createdAt,
    this.lastSignInAt,
  });

  String get name {
    final value = displayName?.trim();

    if (value != null && value.isNotEmpty) {
      return value;
    }

    return 'NEXU User';
  }

  String get initials {
    final parts = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return 'N';

    if (parts.length == 1) {
      return String.fromCharCode(parts.first.runes.first).toUpperCase();
    }

    return (String.fromCharCode(parts.first.runes.first) +
            String.fromCharCode(parts.last.runes.first))
        .toUpperCase();
  }
}
