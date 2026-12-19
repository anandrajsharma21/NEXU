import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/services/firebase_callable_client.dart';
import '../../../core/services/firebase_environment.dart';

typedef InventoryScope = ({String organizationId, String userId});

class InventoryRepository {
  void check(InventoryScope scope) {
    final user = FirebaseEnvironment.auth.currentUser;
    if (user == null || user.uid != scope.userId || !user.emailVerified) {
      throw StateError('Inventory session changed.');
    }
  }

  CollectionReference<Map<String, dynamic>> collection(
    InventoryScope scope,
    String name,
  ) {
    check(scope);
    return FirebaseEnvironment.firestore
        .collection('organizations')
        .doc(scope.organizationId)
        .collection(name);
  }

  Stream<List<Map<String, dynamic>>> watch(
    InventoryScope scope,
    String name, {
    int limit = 200,
  }) async* {
    await for (final snapshot in collection(
      scope,
      name,
    ).limit(limit).snapshots(includeMetadataChanges: true)) {
      check(scope);
      if (snapshot.metadata.isFromCache) {
        yield [];
        continue;
      }
      yield snapshot.docs.map((doc) {
        final data = doc.data();
        if (data['organizationId'] != scope.organizationId) {
          throw StateError('Inventory workspace mismatch.');
        }
        return {...data, 'id': doc.id};
      }).toList();
    }
  }

  String newId(InventoryScope scope) => collection(scope, 'products').doc().id;

  Future<bool> resolvePurchaseReceipt(InventoryScope scope, String id) =>
      _resolvePosting(scope, id, 'purchaseResolveReceipt');

  Future<bool> resolvePurchaseOrder(InventoryScope scope, String id) =>
      _resolvePosting(scope, id, 'purchaseResolveOrder');

  Future<bool> resolveCreditCollection(InventoryScope scope, String id) =>
      _resolvePosting(scope, id, 'salesResolveReceivable');

  Future<bool> resolveSaleReturn(InventoryScope scope, String id) =>
      _resolvePosting(scope, id, 'salesResolveReturn');

  Future<bool> resolvePurchaseSettlement(
    InventoryScope scope,
    String id, {
    required bool refund,
  }) => _resolvePosting(
    scope,
    id,
    'purchaseResolveSettlement',
    kind: refund ? 'refund' : 'payment',
  );

  Future<bool> _resolvePosting(
    InventoryScope scope,
    String id,
    String callable, {
    String? kind,
  }) async {
    check(scope);
    final result = await FirebaseCallableClient().call(callable, {
      'organizationId': scope.organizationId,
      'requestId': id,
      'kind': ?kind,
    });
    check(scope);
    return switch (result) {
      {'status': 'recorded'} => true,
      {'status': 'closed'} => false,
      _ => throw StateError('Posting status unavailable.'),
    };
  }

  Future<void> mutate(
    InventoryScope scope,
    String function,
    Map<String, Object?> payload,
  ) async {
    check(scope);
    final result = await FirebaseCallableClient().call(function, {
      ...payload,
      'organizationId': scope.organizationId,
    });
    check(scope);
    if (result is! Map || result['success'] != true) {
      throw StateError('Inventory confirmation unavailable.');
    }
  }
}
