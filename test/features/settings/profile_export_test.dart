import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/database/models/user_profile.dart';
import 'package:nexu/features/auth/domain/auth_user.dart';
import 'package:nexu/features/settings/domain/profile_export.dart';

void main() {
  const user = AuthUser(
    uid: 'current',
    email: 'sample@example.test',
    displayName: 'माया',
    photoUrl: null,
    emailVerified: true,
  );
  test('personal export preserves Unicode and stored preferences', () {
    const profile = UserProfile(
      uid: 'current',
      displayName: 'माया',
      locale: 'hi_IN',
    );
    final data = jsonDecode(utf8.decode(exportPersonalProfile(user, profile)));
    expect(data['account']['emailVerified'], true);
    expect(data['profile']['displayName'], 'माया');
    expect(data['profile']['locale'], 'hi_IN');
  });
  test('a stale profile from another session cannot be exported', () {
    const profile = UserProfile(uid: 'previous', displayName: 'Previous');
    expect(() => exportPersonalProfile(user, profile), throwsStateError);
  });
}
