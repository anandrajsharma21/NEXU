enum AppPermission {
  // WORKSPACE

  viewWorkspace,
  editWorkspace,
  archiveWorkspace,
  deleteWorkspace,
  transferOwnership,

  // TEAM MANAGEMENT

  viewMembers,
  inviteMembers,
  editMemberRoles,
  suspendMembers,
  removeMembers,

  // DASHBOARD

  viewDashboard,
  viewBusinessHealth,
  viewProfit,

  // FINANCE

  viewFinance,
  viewBalances,
  createTransaction,
  editTransaction,
  deleteTransaction,
  reverseTransaction,
  manageAccounts,
  manageBudgets,

  // EXPENSES

  viewExpenses,
  createExpense,
  editExpense,
  deleteExpense,
  approveExpense,

  // ACCOUNTING

  viewAccounting,
  manageChartOfAccounts,
  createJournalEntry,
  postJournalEntry,
  reverseJournalEntry,
  closeFinancialPeriod,

  // INVENTORY

  viewInventory,
  createProduct,
  editProduct,
  deleteProduct,
  adjustStock,
  transferStock,
  manageWarehouses,
  viewInventoryValuation,

  // SALES

  viewSales,
  createSale,
  editSale,
  cancelSale,
  processRefund,
  applyDiscount,

  // PURCHASES

  viewPurchases,
  createPurchase,
  editPurchase,
  approvePurchase,
  cancelPurchase,

  // INVOICES

  viewInvoices,
  createInvoice,
  editInvoice,
  cancelInvoice,
  recordInvoicePayment,

  // CUSTOMERS

  viewCustomers,
  createCustomer,
  editCustomer,
  deleteCustomer,
  viewCustomerCredit,

  // SUPPLIERS

  viewSuppliers,
  createSupplier,
  editSupplier,
  deleteSupplier,

  // EMPLOYEES

  viewEmployees,
  manageEmployees,
  manageAttendance,
  viewPayroll,
  managePayroll,

  // TAXATION

  viewTaxation,
  manageTaxation,

  // REPORTS

  viewReports,
  exportReports,
  exportBusinessData,

  // AUTOMATION AND AI

  viewInsights,
  manageAutomations,

  // SECURITY

  viewAuditLogs,
  manageSecuritySettings,

  // SUBSCRIPTION

  viewSubscription,
  manageSubscription;

  String get value => name;

  static AppPermission fromValue(String value) {
    return AppPermission.values.firstWhere(
      (permission) => permission.value == value,
      orElse: () =>
          throw const FormatException('Unknown application permission.'),
    );
  }
}
