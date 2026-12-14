import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/core/database/models/firestore_page.dart';

void main() {
  group('FirestorePage', () {
    test('creates empty page', () {
      final page = FirestorePage<String>.empty();

      expect(page.isEmpty, isTrue);
      expect(page.isNotEmpty, isFalse);
      expect(page.count, 0);
      expect(page.hasMore, isFalse);
      expect(page.lastDocument, isNull);
    });

    test('returns correct item count', () {
      final page = FirestorePage<String>(
        items: ['A', 'B', 'C'],
        lastDocument: null,
        hasMore: false,
      );

      expect(page.count, 3);
      expect(page.isNotEmpty, isTrue);
    });

    test('preserves item order', () {
      final page = FirestorePage<int>(
        items: [1, 2, 3],
        lastDocument: null,
        hasMore: false,
      );

      expect(page.items, [1, 2, 3]);
    });

    test('preserves pagination flag', () {
      final page = FirestorePage<int>(
        items: [1, 2, 3],
        lastDocument: null,
        hasMore: true,
      );

      expect(page.hasMore, isTrue);
    });

    test('items cannot be modified', () {
      final page = FirestorePage<String>(
        items: ['A', 'B'],
        lastDocument: null,
        hasMore: false,
      );

      expect(() => page.items.add('C'), throwsUnsupportedError);
    });

    test('original list changes do not affect page', () {
      final items = ['A', 'B'];

      final page = FirestorePage<String>(
        items: items,
        lastDocument: null,
        hasMore: false,
      );

      items.add('C');

      expect(page.count, 2);
      expect(page.items, ['A', 'B']);
    });
  });
}
