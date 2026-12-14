import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/firebase_environment.dart';

import '../database/services/firestore_service.dart';
import '../database/services/organization_firestore_service.dart';

// ==================================================
// FIREBASE FIRESTORE INSTANCE
// ==================================================

final firebaseFirestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseEnvironment.firestore;
});

// ==================================================
// CENTRAL DATABASE SERVICE
// ==================================================

final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  final firestore = ref.watch(firebaseFirestoreProvider);

  return FirestoreService(firestore: firestore);
});

// ==================================================
// ORGANIZATION-SCOPED DATABASE SERVICE
// ==================================================

final organizationFirestoreServiceProvider = Provider.autoDispose
    .family<OrganizationFirestoreService, String>((ref, organizationId) {
      final service = ref.watch(firestoreServiceProvider);

      return OrganizationFirestoreService(
        service: service,
        organizationId: organizationId,
      );
    });
