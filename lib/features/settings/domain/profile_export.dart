import 'dart:convert';
import 'dart:typed_data';

import '../../../core/database/models/user_profile.dart';
import '../../auth/domain/auth_user.dart';

Uint8List exportPersonalProfile(AuthUser user, UserProfile profile) {
  if (profile.uid != user.uid) throw StateError('Account changed.');
  final data = {
    'version': 1,
    'account': {
      'uid': user.uid,
      'email': user.email,
      'emailVerified': user.emailVerified,
      'displayName': user.displayName,
      'photoUrl': user.photoUrl,
      'createdAt': user.createdAt?.toUtc().toIso8601String(),
      'lastSignInAt': user.lastSignInAt?.toUtc().toIso8601String(),
    },
    'profile': {
      'displayName': profile.displayName,
      'email': profile.email,
      'photoUrl': profile.photoUrl,
      'phoneNumber': profile.phoneNumber,
      'defaultOrganizationId': profile.defaultOrganizationId,
      'locale': profile.locale,
      'currency': profile.currency,
      'createdAt': profile.createdAt?.toUtc().toIso8601String(),
      'updatedAt': profile.updatedAt?.toUtc().toIso8601String(),
    },
  };
  return Uint8List.fromList(
    utf8.encode(const JsonEncoder.withIndent('  ').convert(data)),
  );
}
