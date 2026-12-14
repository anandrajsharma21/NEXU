import '../../../core/database/models/user_profile.dart';
import '../../auth/domain/auth_user.dart';

abstract class UserProfileRepository {
  Future<UserProfile?> getProfile(String uid);

  Stream<UserProfile?> watchProfile(String uid);

  Future<void> ensureProfile(AuthUser user);

  Future<void> updateProfile(UserProfile profile);

  Future<void> updateDisplayName({required String uid, required String name});

  Future<void> setDefaultOrganization({
    required String uid,
    required String organizationId,
  });

  Future<void> clearDefaultOrganization(String uid);
}
