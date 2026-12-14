import '../../features/workspace/domain/models/organization_role.dart';
import 'app_permission.dart';

class RolePermissions {
  RolePermissions._();

  // ==================================================
  // OWNER PERMISSIONS
  // ==================================================

  static final Set<AppPermission> _owner = Set<AppPermission>.unmodifiable(
    AppPermission.values,
  );

  // ==================================================
  // ADMIN PERMISSIONS
  // ==================================================

  static const Set<AppPermission> _admin = {
    // Workspace
    AppPermission.viewWorkspace,
    AppPermission.editWorkspace,

    // Team
    AppPermission.viewMembers,
    AppPermission.inviteMembers,
    AppPermission.editMemberRoles,
    AppPermission.suspendMembers,
    AppPermission.removeMembers,

    // Dashboard
    AppPermission.viewDashboard,
    AppPermission.viewBusinessHealth,
    AppPermission.viewProfit,

    // Finance
    AppPermission.viewFinance,
    AppPermission.viewBalances,
    AppPermission.createTransaction,
    AppPermission.editTransaction,
    AppPermission.deleteTransaction,
    AppPermission.reverseTransaction,
    AppPermission.manageAccounts,
    AppPermission.manageBudgets,

    // Expenses
    AppPermission.viewExpenses,
    AppPermission.createExpense,
    AppPermission.editExpense,
    AppPermission.deleteExpense,
    AppPermission.approveExpense,

    // Accounting
    AppPermission.viewAccounting,
    AppPermission.manageChartOfAccounts,
    AppPermission.createJournalEntry,
    AppPermission.postJournalEntry,
    AppPermission.reverseJournalEntry,
    AppPermission.closeFinancialPeriod,

    // Inventory
    AppPermission.viewInventory,
    AppPermission.createProduct,
    AppPermission.editProduct,
    AppPermission.deleteProduct,
    AppPermission.adjustStock,
    AppPermission.transferStock,
    AppPermission.manageWarehouses,
    AppPermission.viewInventoryValuation,

    // Sales
    AppPermission.viewSales,
    AppPermission.createSale,
    AppPermission.editSale,
    AppPermission.cancelSale,
    AppPermission.processRefund,
    AppPermission.applyDiscount,

    // Purchases
    AppPermission.viewPurchases,
    AppPermission.createPurchase,
    AppPermission.editPurchase,
    AppPermission.approvePurchase,
    AppPermission.cancelPurchase,

    // Invoices
    AppPermission.viewInvoices,
    AppPermission.createInvoice,
    AppPermission.editInvoice,
    AppPermission.cancelInvoice,
    AppPermission.recordInvoicePayment,

    // Customers
    AppPermission.viewCustomers,
    AppPermission.createCustomer,
    AppPermission.editCustomer,
    AppPermission.deleteCustomer,
    AppPermission.viewCustomerCredit,

    // Suppliers
    AppPermission.viewSuppliers,
    AppPermission.createSupplier,
    AppPermission.editSupplier,
    AppPermission.deleteSupplier,

    // Employees
    AppPermission.viewEmployees,
    AppPermission.manageEmployees,
    AppPermission.manageAttendance,
    AppPermission.viewPayroll,
    AppPermission.managePayroll,

    // Taxation
    AppPermission.viewTaxation,
    AppPermission.manageTaxation,

    // Reports
    AppPermission.viewReports,
    AppPermission.exportReports,
    AppPermission.exportBusinessData,

    // Automation
    AppPermission.viewInsights,
    AppPermission.manageAutomations,

    // Security
    AppPermission.viewAuditLogs,

    // Subscription
    AppPermission.viewSubscription,
  };

  // ==================================================
  // MANAGER PERMISSIONS
  // ==================================================

  static const Set<AppPermission> _manager = {
    // Workspace
    AppPermission.viewWorkspace,

    // Dashboard
    AppPermission.viewDashboard,

    // Expenses
    AppPermission.viewExpenses,
    AppPermission.createExpense,
    AppPermission.editExpense,

    // Inventory
    AppPermission.viewInventory,
    AppPermission.createProduct,
    AppPermission.editProduct,
    AppPermission.adjustStock,
    AppPermission.transferStock,

    // Sales
    AppPermission.viewSales,
    AppPermission.createSale,
    AppPermission.editSale,
    AppPermission.applyDiscount,

    // Purchases
    AppPermission.viewPurchases,
    AppPermission.createPurchase,
    AppPermission.editPurchase,

    // Invoices
    AppPermission.viewInvoices,
    AppPermission.createInvoice,
    AppPermission.editInvoice,

    // Customers
    AppPermission.viewCustomers,
    AppPermission.createCustomer,
    AppPermission.editCustomer,

    // Suppliers
    AppPermission.viewSuppliers,
    AppPermission.createSupplier,
    AppPermission.editSupplier,

    // Employees
    AppPermission.viewEmployees,
    AppPermission.manageAttendance,
  };

  // ==================================================
  // EMPLOYEE PERMISSIONS
  // ==================================================

  static const Set<AppPermission> _employee = {
    AppPermission.viewWorkspace,
    AppPermission.viewDashboard,

    // Inventory
    AppPermission.viewInventory,

    // Sales
    AppPermission.createSale,

    // Customers
    AppPermission.viewCustomers,
    AppPermission.createCustomer,

    // Invoices
    AppPermission.createInvoice,

    // Expenses
    AppPermission.createExpense,
  };

  // ==================================================
  // GET PERMISSIONS FOR ROLE
  // ==================================================

  static Set<AppPermission> forRole(OrganizationRole role) {
    return switch (role) {
      OrganizationRole.owner => _owner,
      OrganizationRole.admin => _admin,
      OrganizationRole.manager => _manager,
      OrganizationRole.employee => _employee,
    };
  }

  // ==================================================
  // CHECK SINGLE PERMISSION
  // ==================================================

  static bool hasPermission(OrganizationRole role, AppPermission permission) {
    return forRole(role).contains(permission);
  }
}
