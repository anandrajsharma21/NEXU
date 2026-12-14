import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/suppliers/domain/models/supplier.dart';

void main() {
  final now = DateTime.utc(2026, 12, 8);

  Supplier sample({
    String name = 'Aditi Enterprises',
    String organizationId = 'org-1',
    String? email = 'billing@example.com',
    String? gstin,
    DateTime? updatedAt,
  }) {
    return Supplier(
      id: 'supplier-1',
      organizationId: organizationId,
      name: name,
      email: email,
      gstin: gstin,
      createdBy: 'owner-1',
      createdAt: now,
      updatedAt: updatedAt ?? now,
    );
  }

  test('serializes without editable financial balance fields', () {
    final map = sample().toMap();
    expect(map['schemaVersion'], 1);
    expect(map['version'], 1);
    expect(map['organizationId'], 'org-1');
    expect(map.containsKey('outstandingBalanceMinor'), isFalse);
    expect(map.containsKey('creditLimitMinor'), isFalse);
  });

  test('round trips the versioned supplier fields', () {
    final original = sample();
    final decoded = Supplier.fromMap(original.id, original.toMap());
    expect(decoded.name, original.name);
    expect(decoded.email, original.email);
    expect(decoded.isActive, isTrue);
    expect(decoded.createdAt, now);
  });

  test('rejects blank or padded supplier names', () {
    expect(() => sample(name: ' ').toMap(), throwsFormatException);
    expect(() => sample(name: ' Aditi ').toMap(), throwsFormatException);
  });

  test('rejects malformed email and GSTIN', () {
    expect(() => sample(email: 'not-an-email').toMap(), throwsFormatException);
    expect(() => sample(gstin: 'BAD').toMap(), throwsFormatException);
  });

  test('rejects invalid organization paths', () {
    expect(
      () => sample(organizationId: 'other/org').toMap(),
      throwsFormatException,
    );
  });

  test('rejects backwards modification timestamps', () {
    expect(
      () => sample(updatedAt: now.subtract(const Duration(seconds: 1))).toMap(),
      throwsFormatException,
    );
  });

  test('rejects invalid record versions', () {
    final map = sample().toMap()..['version'] = 0;
    expect(() => Supplier.fromMap('supplier-1', map), throwsFormatException);
  });

  test('rejects unknown schema versions', () {
    final map = sample().toMap()..['schemaVersion'] = 2;
    expect(() => Supplier.fromMap('supplier-1', map), throwsFormatException);
  });
}
