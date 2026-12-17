import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/database/directory_records.dart';
import '../../../../core/services/firebase_callable_client.dart';
import '../../domain/models/supplier.dart';
import '../../domain/repositories/supplier_repository.dart';

class SupplierRemoteDataSource {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final FirebaseCallableClient functions;

  SupplierRemoteDataSource({
    required this.firestore,
    required this.auth,
    required this.functions,
  });

  void _checkScope(SupplierScope scope) {
    final user = auth.currentUser;
    if (user == null || user.uid != scope.userId || !user.emailVerified) {
      throw StateError('Supplier session has changed.');
    }
    final id = scope.organizationId;
    if (id.isEmpty || id.length > 128 || id.contains('/') ||
        id == '.' || id == '..' || id.trim() != id) {
      throw ArgumentError('Invalid workspace ID.');
    }
  }

  Stream<DirectoryRecords<Supplier>> watchSuppliers(SupplierScope scope, int limit) async* {
    _checkScope(scope);
    if (limit < 1 || limit > 500) throw ArgumentError('Invalid supplier limit.');
    final query = firestore.collection('organizations')
        .doc(scope.organizationId).collection('suppliers')
        .orderBy('name').limit(limit);
    await for (final snapshot in query.snapshots(includeMetadataChanges: true)) {
      _checkScope(scope);
      // Do not expose cached tenant records before server authorization.
      if (snapshot.metadata.isFromCache) {
        yield const DirectoryRecords<Supplier>.empty();
        continue;
      }
      yield DirectoryRecords<Supplier>.decode(
        snapshot.docs.map((doc) => (id: doc.id, data: doc.data())),
        organizationId: scope.organizationId,
        parse: Supplier.fromMap,
      );
    }
  }

  Future<int> mutate(SupplierScope scope, Supplier supplier,
      String requestId, String action) async {
    _checkScope(scope);
    if (supplier.organizationId != scope.organizationId) {
      throw ArgumentError('Supplier workspace mismatch.');
    }
    SupplierValidators.validate(supplier);
    if (requestId.isEmpty || requestId.length > 128 ||
        requestId.contains('/') || requestId.trim() != requestId ||
        requestId == '.' || requestId == '..') {
      throw ArgumentError('Invalid request ID.');
    }
    final result = await functions.call('supplierMutate', {
      'action': action,
      'organizationId': scope.organizationId,
      'supplierId': supplier.id,
      'requestId': requestId,
      if (action != 'create') 'expectedVersion': supplier.version,
      if (action != 'archive') 'supplier': {
        'name': supplier.name,
        'contactPerson': supplier.contactPerson,
        'email': supplier.email,
        'phone': supplier.phone,
        'billingAddress': supplier.billingAddress,
        'gstin': supplier.gstin,
        'notes': supplier.notes,
      },
    });
    _checkScope(scope);
    if (result is! Map || result['success'] != true ||
        result['id'] != supplier.id || result['version'] is! int ||
        result['version'] != (action == 'create' ? 1 : supplier.version + 1)) {
      throw StateError('Supplier operation confirmation unavailable.');
    }
    return result['version'] as int;
  }
}
