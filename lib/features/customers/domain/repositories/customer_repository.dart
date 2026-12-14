import '../models/customer.dart';

typedef CustomerScope = ({String organizationId, String userId});

abstract interface class CustomerRepository {
  Stream<List<Customer>> watchCustomers(CustomerScope scope, {int limit = 100});
  Future<int> create(CustomerScope scope, Customer customer, String requestId);
  Future<int> edit(CustomerScope scope, Customer customer, String requestId);
  Future<int> archive(CustomerScope scope, Customer customer, String requestId);
}
