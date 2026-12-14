import 'firestore_collections.dart';

class FirestorePaths {
  FirestorePaths._();

  // ==================================================
  // VALIDATE PATH SEGMENT
  // ==================================================

  static String _validateSegment(String value) {
    if (value.trim().isEmpty ||
        value.contains('/') ||
        value == '.' ||
        value == '..' ||
        value != value.trim()) {
      throw ArgumentError('Invalid Firestore path segment.');
    }

    return value;
  }

  // ==================================================
  // USER PATHS
  // ==================================================

  static String get users => FirestoreCollections.users;

  static String user(String userId) {
    return '$users/${_validateSegment(userId)}';
  }

  static String userMemberships(String userId) {
    return '${user(userId)}/'
        '${FirestoreCollections.memberships}';
  }

  static String userMembership(String userId, String organizationId) {
    return '${userMemberships(userId)}/'
        '${_validateSegment(organizationId)}';
  }

  // ==================================================
  // ORGANIZATION PATHS
  // ==================================================

  static String get organizations => FirestoreCollections.organizations;

  static String organization(String organizationId) {
    return '$organizations/'
        '${_validateSegment(organizationId)}';
  }

  // ==================================================
  // GENERIC ORGANIZATION COLLECTION
  // ==================================================

  static String organizationCollection(
    String organizationId,
    String collection,
  ) {
    return '${organization(organizationId)}/'
        '${_validateSegment(collection)}';
  }

  // ==================================================
  // GENERIC ORGANIZATION DOCUMENT
  // ==================================================

  static String organizationDocument(
    String organizationId,
    String collection,
    String documentId,
  ) {
    return '${organizationCollection(organizationId, collection)}/${_validateSegment(documentId)}';
  }

  // ==================================================
  // MEMBERS
  // ==================================================

  static String members(String organizationId) {
    return organizationCollection(organizationId, FirestoreCollections.members);
  }

  static String member(String organizationId, String userId) {
    return organizationDocument(
      organizationId,
      FirestoreCollections.members,
      userId,
    );
  }

  // ==================================================
  // BRANCHES
  // ==================================================

  static String branches(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.branches,
    );
  }

  // ==================================================
  // FINANCE
  // ==================================================

  static String accounts(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.accounts,
    );
  }

  static String transactions(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.transactions,
    );
  }

  static String expenses(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.expenses,
    );
  }

  // ==================================================
  // INVENTORY
  // ==================================================

  static String products(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.products,
    );
  }

  static String product(String organizationId, String productId) {
    return organizationDocument(
      organizationId,
      FirestoreCollections.products,
      productId,
    );
  }

  static String stockMovements(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.stockMovements,
    );
  }

  // ==================================================
  // SALES AND PURCHASES
  // ==================================================

  static String sales(String organizationId) {
    return organizationCollection(organizationId, FirestoreCollections.sales);
  }

  static String purchases(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.purchases,
    );
  }

  // ==================================================
  // INVOICES
  // ==================================================

  static String invoices(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.invoices,
    );
  }

  // ==================================================
  // CUSTOMERS AND SUPPLIERS
  // ==================================================

  static String customers(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.customers,
    );
  }

  static String suppliers(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.suppliers,
    );
  }

  // ==================================================
  // ACCOUNTING
  // ==================================================

  static String journalEntries(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.journalEntries,
    );
  }

  // ==================================================
  // AUDIT LOGS
  // ==================================================

  static String auditLogs(String organizationId) {
    return organizationCollection(
      organizationId,
      FirestoreCollections.auditLogs,
    );
  }

  // ==================================================
  // INVITATIONS
  // ==================================================

  static String get invitations => FirestoreCollections.invitations;

  static String invitation(String invitationId) {
    return '$invitations/'
        '${_validateSegment(invitationId)}';
  }

  // ==================================================
  // SUBSCRIPTIONS
  // ==================================================

  static String get subscriptions => FirestoreCollections.subscriptions;

  static String subscription(String organizationId) {
    return '$subscriptions/'
        '${_validateSegment(organizationId)}';
  }
}
