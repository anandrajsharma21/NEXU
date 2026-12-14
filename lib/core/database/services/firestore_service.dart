import 'package:cloud_firestore/cloud_firestore.dart';

import '../../services/firebase_environment.dart';

import '../models/database_failure.dart';
import '../models/firestore_page.dart';
import 'firestore_error_mapper.dart';

class FirestoreService {
  final FirebaseFirestore _firestore;

  FirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseEnvironment.firestore;

  // ==================================================
  // DOCUMENT REFERENCE
  // ==================================================

  DocumentReference<Map<String, dynamic>> document(String path) {
    return _firestore.doc(path);
  }

  // ==================================================
  // COLLECTION REFERENCE
  // ==================================================

  CollectionReference<Map<String, dynamic>> collection(String path) {
    return _firestore.collection(path);
  }

  // ==================================================
  // GENERATE DOCUMENT ID
  // ==================================================

  String generateId(String collectionPath) {
    return collection(collectionPath).doc().id;
  }

  // ==================================================
  // SERVER TIMESTAMP
  // ==================================================

  FieldValue serverTimestamp() {
    return FieldValue.serverTimestamp();
  }

  // ==================================================
  // ERROR HANDLING
  // ==================================================

  Future<T> _execute<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on FirebaseException catch (error) {
      throw FirestoreErrorMapper.map(error);
    }
  }

  // ==================================================
  // GET DOCUMENT
  // ==================================================

  Future<DocumentSnapshot<Map<String, dynamic>>> getDocument(
    String path, {
    GetOptions? options,
  }) {
    return _execute(() => document(path).get(options));
  }

  // ==================================================
  // CHECK DOCUMENT EXISTS
  // ==================================================

  Future<bool> documentExists(String path, {GetOptions? options}) async {
    final snapshot = await getDocument(path, options: options);

    return snapshot.exists;
  }

  // ==================================================
  // GET TYPED DOCUMENT
  // ==================================================

  Future<T?> getModel<T>({
    required String path,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
    GetOptions? options,
  }) async {
    final snapshot = await getDocument(path, options: options);

    if (!snapshot.exists) {
      return null;
    }

    return fromFirestore(snapshot);
  }

  // ==================================================
  // CREATE DOCUMENT WITHOUT OVERWRITING
  // ==================================================

  Future<void> createDocument({
    required String path,
    required Map<String, dynamic> data,
  }) {
    return _execute<void>(() async {
      final reference = document(path);

      await _firestore.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(reference);

        if (snapshot.exists) {
          throw const DatabaseFailure(
            type: DatabaseFailureType.alreadyExists,
            message: 'This record already exists.',
          );
        }

        transaction.set(reference, data);
      });
    });
  }

  // ==================================================
  // SET DOCUMENT
  // ==================================================

  Future<void> setDocument({
    required String path,
    required Map<String, dynamic> data,
    bool merge = true,
  }) {
    return _execute<void>(
      () => document(path).set(data, SetOptions(merge: merge)),
    );
  }

  // ==================================================
  // ADD DOCUMENT WITH AUTOMATIC ID
  // ==================================================

  Future<String> addDocument({
    required String collectionPath,
    required Map<String, dynamic> data,
  }) {
    return _execute<String>(() async {
      final reference = await collection(collectionPath).add(data);

      return reference.id;
    });
  }

  // ==================================================
  // UPDATE DOCUMENT
  // ==================================================

  Future<void> updateDocument({
    required String path,
    required Map<String, dynamic> data,
  }) {
    return _execute<void>(() => document(path).update(data));
  }

  // ==================================================
  // DELETE DOCUMENT
  // ==================================================

  Future<void> deleteDocument(String path) {
    return _execute<void>(() => document(path).delete());
  }

  // ==================================================
  // WATCH SINGLE DOCUMENT
  // ==================================================

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchDocument(
    String path, {
    bool includeMetadataChanges = false,
  }) async* {
    try {
      yield* document(path)
          .snapshots(includeMetadataChanges: includeMetadataChanges);
    } on FirebaseException catch (error) {
      throw FirestoreErrorMapper.map(error);
    }
  }

  // ==================================================
  // WATCH TYPED DOCUMENT
  // ==================================================

  Stream<T?> watchModel<T>({
    required String path,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
    bool includeMetadataChanges = false,
  }) {
    return watchDocument(
      path,
      includeMetadataChanges: includeMetadataChanges,
    ).map((snapshot) {
      if (!snapshot.exists) {
        return null;
      }

      return fromFirestore(snapshot);
    });
  }

  // ==================================================
  // GET QUERY SNAPSHOT
  // ==================================================

  Future<QuerySnapshot<Map<String, dynamic>>> getQuery(
    Query<Map<String, dynamic>> query, {
    GetOptions? options,
  }) {
    return _execute(() => query.get(options));
  }

  // ==================================================
  // GET TYPED QUERY RESULTS
  // ==================================================

  Future<List<T>> getModels<T>({
    required Query<Map<String, dynamic>> query,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
    GetOptions? options,
  }) async {
    final snapshot = await getQuery(query, options: options);

    return List<T>.unmodifiable(snapshot.docs.map(fromFirestore));
  }

  // ==================================================
  // WATCH QUERY
  // ==================================================

  Stream<QuerySnapshot<Map<String, dynamic>>> watchQuery(
    Query<Map<String, dynamic>> query, {
    bool includeMetadataChanges = false,
  }) async* {
    try {
      yield* query.snapshots(includeMetadataChanges: includeMetadataChanges);
    } on FirebaseException catch (error) {
      throw FirestoreErrorMapper.map(error);
    }
  }

  // ==================================================
  // WATCH TYPED QUERY RESULTS
  // ==================================================

  Stream<List<T>> watchModels<T>({
    required Query<Map<String, dynamic>> query,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
    bool includeMetadataChanges = false,
  }) {
    return watchQuery(
      query,
      includeMetadataChanges: includeMetadataChanges,
    ).map((snapshot) => List<T>.unmodifiable(snapshot.docs.map(fromFirestore)));
  }

  // ==================================================
  // CURSOR-BASED PAGINATION
  // ==================================================

  Future<FirestorePage<T>> getPage<T>({
    required Query<Map<String, dynamic>> query,
    required T Function(DocumentSnapshot<Map<String, dynamic>> document)
    fromFirestore,
    int pageSize = 20,
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    GetOptions? options,
  }) async {
    if (pageSize < 1 || pageSize > 100) {
      throw ArgumentError.value(
        pageSize,
        'pageSize',
        'Page size must be between 1 and 100.',
      );
    }

    // Read one extra document to detect
    // whether another page exists.

    var paginatedQuery = query.limit(pageSize + 1);

    if (startAfter != null) {
      paginatedQuery = paginatedQuery.startAfterDocument(startAfter);
    }

    final snapshot = await getQuery(paginatedQuery, options: options);

    if (snapshot.docs.isEmpty) {
      return FirestorePage<T>.empty();
    }

    final hasMore = snapshot.docs.length > pageSize;

    final documents = snapshot.docs.take(pageSize).toList();

    return FirestorePage<T>(
      items: documents.map(fromFirestore).toList(),
      lastDocument: documents.last,
      hasMore: hasMore,
    );
  }

  // ==================================================
  // COUNT DOCUMENTS
  // ==================================================

  Future<int> countDocuments(Query<Map<String, dynamic>> query) {
    return _execute<int>(() async {
      final snapshot = await query.count().get();

      final count = snapshot.count;

      if (count == null) {
        throw const DatabaseFailure(
          type: DatabaseFailureType.unknown,
          message: 'Unable to count records.',
        );
      }

      return count;
    });
  }

  // ==================================================
  // ATOMIC BATCH WRITES
  // ==================================================

  Future<void> runBatch(void Function(WriteBatch batch) operations) {
    return _execute<void>(() async {
      final batch = _firestore.batch();

      operations(batch);

      await batch.commit();
    });
  }

  // ==================================================
  // FIRESTORE TRANSACTION
  // ==================================================

  Future<T> runTransaction<T>(
    Future<T> Function(Transaction transaction) operation, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) {
    return _execute<T>(
      () => _firestore.runTransaction<T>(
        operation,
        timeout: timeout,
        maxAttempts: maxAttempts,
      ),
    );
  }
}
