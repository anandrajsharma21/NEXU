class FirestoreCollections {
  FirestoreCollections._();

  // ROOT COLLECTIONS

  static const String users = 'users';

  static const String organizations = 'organizations';

  static const String invitations = 'invitations';

  static const String subscriptions = 'subscriptions';

  // USER SUBCOLLECTIONS

  static const String memberships = 'memberships';

  static const String devices = 'devices';

  static const String preferences = 'preferences';

  // ORGANIZATION MANAGEMENT

  static const String members = 'members';

  static const String branches = 'branches';

  static const String settings = 'settings';

  static const String employees = 'employees';

  // FINANCE

  static const String accounts = 'accounts';

  static const String transactions = 'transactions';

  static const String expenses = 'expenses';

  static const String budgets = 'budgets';

  static const String recurringTransactions = 'recurring_transactions';

  static const String transfers = 'transfers';

  // ACCOUNTING

  static const String chartOfAccounts = 'chart_of_accounts';

  static const String journalEntries = 'journal_entries';

  static const String financialPeriods = 'financial_periods';

  // INVENTORY

  static const String products = 'products';

  static const String categories = 'categories';

  static const String warehouses = 'warehouses';

  static const String stockMovements = 'stock_movements';

  static const String stockCounts = 'stock_counts';

  static const String productBatches = 'product_batches';

  // SALES AND PURCHASES

  static const String sales = 'sales';

  static const String purchases = 'purchases';

  static const String refunds = 'refunds';

  static const String payments = 'payments';

  static const String quotations = 'quotations';

  // INVOICES

  static const String invoices = 'invoices';

  static const String creditNotes = 'credit_notes';

  static const String debitNotes = 'debit_notes';

  // CUSTOMER AND SUPPLIER MANAGEMENT

  static const String customers = 'customers';

  static const String suppliers = 'suppliers';

  // EMPLOYEE MANAGEMENT

  static const String attendance = 'attendance';

  static const String payroll = 'payroll';

  // TAXATION

  static const String taxRecords = 'tax_records';

  static const String taxRates = 'tax_rates';

  // ANALYTICS AND REPORTS

  static const String reports = 'reports';

  static const String analytics = 'analytics';

  // AUTOMATION AND INTELLIGENCE

  static const String automations = 'automations';

  static const String insights = 'insights';

  // NOTIFICATIONS AND SECURITY

  static const String notifications = 'notifications';

  static const String auditLogs = 'audit_logs';

  static const String approvals = 'approvals';

  static const String counters = 'counters';
}
