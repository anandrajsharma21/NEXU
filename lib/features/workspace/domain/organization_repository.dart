import '../../auth/domain/auth_user.dart';

import 'models/business_type.dart';
import 'models/organization.dart';

abstract class OrganizationRepository {
  Future<Organization?> getOrganization(String organizationId);

  Stream<Organization?> watchOrganization(String organizationId);

  Future<String> createOrganization({
    required AuthUser owner,
    required String name,
    required BusinessType businessType,
    String? legalName,
    String? email,
    String? phone,
    String? address,
    String? gstin,
  });

  Future<void> updateOrganization(
    Organization organization, {
    required Organization original,
  });
}
