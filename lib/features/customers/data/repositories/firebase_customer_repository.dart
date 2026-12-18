import '../../../../core/database/directory_records.dart';
import '../../domain/models/customer.dart';
import '../../domain/repositories/customer_repository.dart';
import '../datasources/customer_remote_datasource.dart';

class FirebaseCustomerRepository implements CustomerRepository {
  final CustomerRemoteDataSource remote;
  FirebaseCustomerRepository({required this.remote});

  @override
  Stream<DirectoryRecords<Customer>> watchCustomers(CustomerScope scope, {int limit = 100}) =>
      remote.watchCustomers(scope, limit);

  @override
  Future<int> create(CustomerScope scope, Customer customer, String requestId) =>
      remote.mutate(scope, customer, requestId, 'create');

  @override
  Future<int> edit(CustomerScope scope, Customer customer, String requestId) =>
      remote.mutate(scope, customer, requestId, 'edit');

  @override
  Future<int> archive(CustomerScope scope, Customer customer, String requestId) =>
      remote.mutate(scope, customer, requestId, 'archive');
}
