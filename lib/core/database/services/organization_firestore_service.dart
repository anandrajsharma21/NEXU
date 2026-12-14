import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/firestore_paths.dart';
import '../models/firestore_page.dart';
import 'firestore_service.dart';

class OrganizationFirestoreService {
  final FirestoreService _service;

  final String organizationId;

  OrganizationFirestoreService({
    required this._service,
    required this.organizationId,
  }) {
    FirestorePaths.organization(organizationId);
  }

  // ==================================================
  // ORGANIZATION PATH
  // ==================================================

  String get organizationPath => FirestorePaths.organization(organizationId);

  // ==================================================
  // COLLECTION PATH
  // ==================================================

  String collectionPath(String collectionName) {
    return FirestorePaths.organizationCollection(
      organizationId,
      collectionName,
    );
  }

  // ==================================================
  // DOCUMENT PATH
  // ==================================================

  String documentPath({
    required String collectionName,
    required String documentId,
  }) {
    return FirestorePaths.organizationDocument(
      organizationId,
      collectionName,
      documentId,
    );
  }

  // ==================================================
  // ORGANIZATION REFERENCE
  // ==================================================

  DocumentReference<Map<String, dynamic>> get organizationReference {
    return _service.document(organizationPath);
  }

  // ==================================================
  // COLLECTION REFERENCE
  // ==================================================

  CollectionReference<Map<String, dynamic>> collection(String collectionName) {
    return _service.collection(collectionPath(collectionName));
  }

  // ==================================================
  // DOCUMENT REFERENCE
  // ==================================================

  DocumentReference<Map<String, dynamic>> document({
    required String collectionName,
    required String documentId,
  }) {
    return _service.document(
      documentPath(collectionName: collectionName, documentId: documentId),
    );
  }

  // ==================================================
  // GENERATE ID
  // ==================================================

  String generateId(String collectionName) {
    return _service.generateId(collectionPath(collectionName));
  }

  // ==================================================
  // GET MODEL
  // ==================================================

  Future<T?> getModel<T>({
    required String collectionName,
    required String documentId,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
    GetOptions? options,
  }) {
    return _service.getModel<T>(
      path: documentPath(
        collectionName: collectionName,
        documentId: documentId,
      ),
      fromFirestore: fromFirestore,
      options: options,
    );
  }

  // ==================================================
  // CREATE DOCUMENT
  // ==================================================

  Future<void> createDocument({
    required String collectionName,
    required String documentId,
    required Map<String, dynamic> data,
  }) {
    return _service.createDocument(
      path: documentPath(
        collectionName: collectionName,
        documentId: documentId,
      ),
      data: data,
    );
  }

  // ==================================================
  // ADD DOCUMENT
  // ==================================================

  Future<String> addDocument({
    required String collectionName,
    required Map<String, dynamic> data,
  }) {
    return _service.addDocument(
      collectionPath: collectionPath(collectionName),
      data: data,
    );
  }

  // ==================================================
  // UPDATE DOCUMENT
  // ==================================================

  Future<void> updateDocument({
    required String collectionName,
    required String documentId,
    required Map<String, dynamic> data,
  }) {
    return _service.updateDocument(
      path: documentPath(
        collectionName: collectionName,
        documentId: documentId,
      ),
      data: data,
    );
  }

  // ==================================================
  // DELETE DOCUMENT
  // ==================================================

  Future<void> deleteDocument({
    required String collectionName,
    required String documentId,
  }) {
    return _service.deleteDocument(
      documentPath(collectionName: collectionName, documentId: documentId),
    );
  }

  // ==================================================
  // WATCH MODEL
  // ==================================================

  Stream<T?> watchModel<T>({
    required String collectionName,
    required String documentId,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
  }) {
    return _service.watchModel<T>(
      path: documentPath(
        collectionName: collectionName,
        documentId: documentId,
      ),
      fromFirestore: fromFirestore,
    );
  }

  // ==================================================
  // WATCH COLLECTION
  // ==================================================

  Stream<List<T>> watchModels<T>({
    required String collectionName,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
    Query<Map<String, dynamic>> Function(
      CollectionReference<Map<String, dynamic>> collection,
    )?
    buildQuery,
  }) {
    final reference = collection(collectionName);

    final query = buildQuery?.call(reference) ?? reference;

    return _service.watchModels<T>(query: query, fromFirestore: fromFirestore);
  }

  // ==================================================
  // PAGINATION
  // ==================================================

  Future<FirestorePage<T>> getPage<T>({
    required String collectionName,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
    required Query<Map<String, dynamic>> Function(
      CollectionReference<Map<String, dynamic>> collection,
    )
    buildQuery,
    int pageSize = 20,
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    GetOptions? options,
  }) {
    final query = buildQuery(collection(collectionName));

    return _service.getPage<T>(
      query: query,
      fromFirestore: fromFirestore,
      pageSize: pageSize,
      startAfter: startAfter,
      options: options,
    );
  }
}
