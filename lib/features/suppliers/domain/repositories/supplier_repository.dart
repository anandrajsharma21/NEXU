import '../models/supplier.dart';

typedef SupplierScope = ({String organizationId, String userId});

abstract interface class SupplierRepository {
  Stream<List<Supplier>> watchSuppliers(SupplierScope scope, {int limit = 100});
  Future<int> create(SupplierScope scope, Supplier supplier, String requestId);
  Future<int> edit(SupplierScope scope, Supplier supplier, String requestId);
  Future<int> archive(SupplierScope scope, Supplier supplier, String requestId);
}
