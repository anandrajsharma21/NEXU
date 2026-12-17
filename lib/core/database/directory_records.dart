class DirectoryRecords<T> {
  const DirectoryRecords.empty() : items = const [], skipped = 0;

  DirectoryRecords._(List<T> records, this.skipped)
    : items = List<T>.unmodifiable(records);

  final List<T> items;
  final int skipped;

  factory DirectoryRecords.decode(
    Iterable<({String id, Map<String, dynamic> data})> documents, {
    required String organizationId,
    required T Function(String id, Map<String, dynamic> data) parse,
  }) {
    final records = <T>[];
    var skipped = 0;
    for (final document in documents) {
      final owner = document.data['organizationId'];
      if (owner != null && owner != organizationId) {
        throw StateError('Directory workspace mismatch.');
      }
      try {
        records.add(parse(document.id, document.data));
      } on FormatException {
        skipped++;
      } on TypeError {
        skipped++;
      }
    }
    return DirectoryRecords._(records, skipped);
  }
}
