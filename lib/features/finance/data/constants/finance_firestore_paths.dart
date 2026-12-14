abstract final class FinanceFirestorePaths {
  static const String accountsCollection = 'financialAccounts';

  static const String transactionsCollection = 'financialTransactions';

  static const String categoriesCollection = 'transactionCategories';

  static const String auditLogsCollection = 'financeAuditLogs';

  static String _validateId(String id) {
    if (id.trim().isEmpty || id.contains('/') || id == '.' || id == '..') {
      throw ArgumentError('Invalid Firestore document ID');
    }

    return id;
  }

  static String organization(String organizationId) {
    return 'organizations/${_validateId(organizationId)}';
  }

  static String accounts(String organizationId) {
    return '${organization(organizationId)}'
        '/$accountsCollection';
  }

  static String account(String organizationId, String accountId) {
    return '${accounts(organizationId)}'
        '/${_validateId(accountId)}';
  }

  static String transactions(String organizationId) {
    return '${organization(organizationId)}'
        '/$transactionsCollection';
  }

  static String transaction(String organizationId, String transactionId) {
    return '${transactions(organizationId)}'
        '/${_validateId(transactionId)}';
  }

  static String categories(String organizationId) {
    return '${organization(organizationId)}'
        '/$categoriesCollection';
  }

  static String category(String organizationId, String categoryId) {
    return '${categories(organizationId)}'
        '/${_validateId(categoryId)}';
  }

  static String auditLogs(String organizationId) {
    return '${organization(organizationId)}'
        '/$auditLogsCollection';
  }

  static String auditLog(String organizationId, String auditId) {
    return '${auditLogs(organizationId)}'
        '/${_validateId(auditId)}';
  }
}
