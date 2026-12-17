import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/database/directory_records.dart';
import '../../../../core/services/firebase_callable_client.dart';
import '../../domain/models/customer.dart';
import '../../domain/repositories/customer_repository.dart';

class CustomerRemoteDataSource {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final FirebaseCallableClient functions;

  CustomerRemoteDataSource({
    required this.firestore,
    required this.auth,
    required this.functions,
  });

  void _checkScope(CustomerScope scope) {
    final user = auth.currentUser;
    if (user == null || user.uid != scope.userId || !user.emailVerified) {
      throw StateError('Customer session has changed.');
    }
    final id = scope.organizationId;
    if (id.isEmpty || id.length > 128 || id.contains('/') ||
        id == '.' || id == '..' || id.trim() != id) {
      throw ArgumentError('Invalid workspace ID.');
    }
  }

  Stream<DirectoryRecords<Customer>> watchCustomers(CustomerScope scope, int limit) async* {
    _checkScope(scope);
    if (limit < 1 || limit > 500) throw ArgumentError('Invalid customer limit.');
    final query = firestore.collection('organizations')
        .doc(scope.organizationId).collection('customers')
        .orderBy('name').limit(limit);
    await for (final snapshot in query.snapshots(includeMetadataChanges: true)) {
      _checkScope(scope);
      // Do not expose cached tenant records before server authorization.
      if (snapshot.metadata.isFromCache) {
        yield const DirectoryRecords<Customer>.empty();
        continue;
      }
      yield DirectoryRecords<Customer>.decode(
        snapshot.docs.map((doc) => (id: doc.id, data: doc.data())),
        organizationId: scope.organizationId,
        parse: Customer.fromMap,
      );
    }
  }

  Future<int> mutate(CustomerScope scope, Customer customer,
      String requestId, String action) async {
    _checkScope(scope);
    if (customer.organizationId != scope.organizationId) {
      throw ArgumentError('Customer workspace mismatch.');
    }
    CustomerValidators.validate(customer);
    if (requestId.isEmpty || requestId.length > 128 ||
        requestId.contains('/') || requestId.trim() != requestId ||
        requestId == '.' || requestId == '..') {
      throw ArgumentError('Invalid request ID.');
    }
    final result = await functions.call('customerMutate', {
      'action': action,
      'organizationId': scope.organizationId,
      'customerId': customer.id,
      'requestId': requestId,
      if (action != 'create') 'expectedVersion': customer.version,
      if (action != 'archive') 'customer': {
        'name': customer.name,
        'contactPerson': customer.contactPerson,
        'email': customer.email,
        'phone': customer.phone,
        'billingAddress': customer.billingAddress,
        'gstin': customer.gstin,
        'notes': customer.notes,
      },
    });
    _checkScope(scope);
    if (result is! Map || result['success'] != true ||
        result['id'] != customer.id || result['version'] is! int ||
        result['version'] != (action == 'create' ? 1 : customer.version + 1)) {
      throw StateError('Customer operation confirmation unavailable.');
    }
    return result['version'] as int;
  }
}
