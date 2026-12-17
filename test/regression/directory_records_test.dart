import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/database/directory_records.dart';

void main() {
  DirectoryRecords<String> decode(
    List<({String id, Map<String, dynamic> data})> docs,
  ) => DirectoryRecords.decode(
    docs,
    organizationId: 'workspace',
    parse: (id, data) => data['name'] as String,
  );

  test('an incomplete record does not hide another contact', () {
    final result = decode([
      (id: 'incomplete', data: {'organizationId': 'workspace'}),
      (
        id: 'valid',
        data: {'organizationId': 'workspace', 'name': 'Valid contact'},
      ),
    ]);
    expect(result.items, ['Valid contact']);
    expect(result.skipped, 1);
  });

  test('records with a conflicting workspace are rejected', () {
    expect(
      () => decode([
        (id: 'foreign', data: {'organizationId': 'other'}),
      ]),
      throwsStateError,
    );
  });
}
