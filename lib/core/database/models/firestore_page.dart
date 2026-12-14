import 'package:cloud_firestore/cloud_firestore.dart';

class FirestorePage<T> {
  final List<T> items;

  final DocumentSnapshot<Map<String, dynamic>>? lastDocument;

  final bool hasMore;

  FirestorePage({
    required List<T> items,
    required this.lastDocument,
    required this.hasMore,
  }) : items = List<T>.unmodifiable(items);

  factory FirestorePage.empty() {
    return FirestorePage<T>(items: <T>[], lastDocument: null, hasMore: false);
  }

  int get count => items.length;

  bool get isEmpty => items.isEmpty;

  bool get isNotEmpty => items.isNotEmpty;
}
