import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/directory_records.dart';
import '../../../../core/security/app_permission.dart';
import '../../../../core/services/firebase_callable_client.dart';
import '../../../../core/services/firebase_environment.dart';
import '../../../workspace/presentation/providers/workspace_provider.dart';
import '../../data/datasources/supplier_remote_datasource.dart';
import '../../data/repositories/firebase_supplier_repository.dart';
import '../../domain/models/supplier.dart';
import '../../domain/repositories/supplier_repository.dart';

final supplierRepositoryProvider = Provider<SupplierRepository>((ref) {
  return FirebaseSupplierRepository(remote: SupplierRemoteDataSource(
    firestore: FirebaseEnvironment.firestore,
    auth: FirebaseEnvironment.auth,
    functions: FirebaseCallableClient(),
  ));
});

final supplierScopeProvider = Provider.autoDispose<SupplierScope?>((ref) {
  final workspace = ref.watch(currentWorkspaceProvider);
  final canView = ref.watch(hasPermissionProvider(AppPermission.viewSuppliers));
  if (workspace == null || !canView) return null;
  return (organizationId: workspace.organizationId, userId: workspace.member.userId);
});

final suppliersProvider =
    StreamProvider.autoDispose.family<DirectoryRecords<Supplier>, SupplierScope>((ref, scope) {
  if (ref.watch(supplierScopeProvider) != scope) {
    return Stream.value(const DirectoryRecords<Supplier>.empty());
  }
  return ref.watch(supplierRepositoryProvider).watchSuppliers(scope);
});
