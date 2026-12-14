class InventoryCategory {
  InventoryCategory({
    required this.id,
    required this.organizationId,
    required this.name,
    this.isArchived = false,
  }) {
    if (id.trim().isEmpty ||
        organizationId.trim().isEmpty ||
        name.trim().isEmpty ||
        name.trim().length > 100) {
      throw ArgumentError('Invalid inventory category.');
    }
  }

  final String id;
  final String organizationId;
  final String name;
  final bool isArchived;
}
