import '../../../../core/database/directory_records.dart';
import '../../domain/models/supplier.dart';
import '../../domain/repositories/supplier_repository.dart';
import '../datasources/supplier_remote_datasource.dart';

class FirebaseSupplierRepository implements SupplierRepository {
  final SupplierRemoteDataSource remote;
  FirebaseSupplierRepository({required this.remote});

  @override
  Stream<DirectoryRecords<Supplier>> watchSuppliers(SupplierScope scope, {int limit = 100}) =>
      remote.watchSuppliers(scope, limit);

  @override
  Future<int> create(SupplierScope scope, Supplier supplier, String requestId) =>
      remote.mutate(scope, supplier, requestId, 'create');

  @override
  Future<int> edit(SupplierScope scope, Supplier supplier, String requestId) =>
      remote.mutate(scope, supplier, requestId, 'edit');

  @override
  Future<int> archive(SupplierScope scope, Supplier supplier, String requestId) =>
      remote.mutate(scope, supplier, requestId, 'archive');
}
