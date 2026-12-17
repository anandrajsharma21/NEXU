import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/directory_records.dart';
import '../../../../core/security/app_permission.dart';
import '../../../../core/services/firebase_callable_client.dart';
import '../../../../core/services/firebase_environment.dart';
import '../../../workspace/presentation/providers/workspace_provider.dart';
import '../../data/datasources/customer_remote_datasource.dart';
import '../../data/repositories/firebase_customer_repository.dart';
import '../../domain/models/customer.dart';
import '../../domain/repositories/customer_repository.dart';

final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  return FirebaseCustomerRepository(remote: CustomerRemoteDataSource(
    firestore: FirebaseEnvironment.firestore,
    auth: FirebaseEnvironment.auth,
    functions: FirebaseCallableClient(),
  ));
});

final customerScopeProvider = Provider.autoDispose<CustomerScope?>((ref) {
  final workspace = ref.watch(currentWorkspaceProvider);
  final canView = ref.watch(hasPermissionProvider(AppPermission.viewCustomers));
  if (workspace == null || !canView) return null;
  return (organizationId: workspace.organizationId, userId: workspace.member.userId);
});

final customersProvider =
    StreamProvider.autoDispose.family<DirectoryRecords<Customer>, CustomerScope>((ref, scope) {
  if (ref.watch(customerScopeProvider) != scope) {
    return Stream.value(const DirectoryRecords<Customer>.empty());
  }
  return ref.watch(customerRepositoryProvider).watchCustomers(scope);
});
