import {collectSupplierRefund} from "./purchases/purchase.refund";
import {returnPurchase} from "./purchases/purchase.return";
import {paySupplier} from "./purchases/purchase.payment";
import {
  resolvePurchaseSettlement,
} from "./purchases/purchase.settlementRecovery";
import {
  cancelPurchaseOrder, createPurchaseOrder, receivePurchase,
  resolvePurchaseOrder, resolvePurchaseReceipt,
} from "./purchases/purchase.receive";
import {
  collectReceivable, resolveReceivableCollection,
} from "./sales/sales.receivable";
import {postSalesFinance} from "./sales/sales.finance";
import {confirmRefund} from "./sales/sales.refund";
import {resolveSaleReturn, returnSale} from "./sales/sales.return";
import {voidInvoice} from "./invoices/invoice.void";
import {createInvoice} from "./invoices/invoice.create";
import {listInvoices} from "./invoices/invoice.list";
import {editInvoice} from "./invoices/invoice.edit";
import {issueInvoice} from "./invoices/invoice.issue";
import {teamRoster, teamUpdate} from "./team/team.handlers";
import {checkout, resolveCheckout} from "./sales/sales.checkout";
import {cancelSale} from "./sales/sales.cancel";
import {setGlobalOptions} from "firebase-functions";
import {onCall} from "firebase-functions/v2/https";
import {mutateCategory} from "./inventory/inventory.categories";
import {createProduct} from "./inventory/inventory.products";
import {adjustStock} from "./inventory/inventory.stock";
import {updateProduct, archiveProduct} from "./inventory/inventory.edit";
import {mutateSupplier} from "./suppliers/supplier.handlers";
import {mutateCustomer} from "./customers/customer.handlers";
import * as finance from "./finance/finance.handlers";
import {setDefaultAccount} from "./finance/finance.default";
import {
  addFinanceCategory, archiveFinanceCategory, restoreFinanceCategory,
} from "./finance/finance.categories";
import {
  monthlyActivity, outstandingBalances, setExpenseBudget,
} from "./finance/finance.report";
import {
  journalOverview, journalPeriod, postJournal, resolveJournal, reverseJournal,
} from "./finance/finance.journal";
import {readSubscription} from "./workspace/workspace.subscription";
import {exportWorkspace} from "./workspace/workspace.export";
import {
  getWorkspaceLifecycle, listArchivedWorkspaces, setWorkspaceArchived,
} from "./workspace/workspace.lifecycle";
import {
  listMembers, offerOwnership, resolveOwnership, updateMember,
} from "./workspace/workspace.members";
import * as warehouse from "./inventory/inventory.warehouse";

import * as invitations from "./workspace/workspace.invitations";

setGlobalOptions({maxInstances: 10});

export const financeCreateAccount = onCall(finance.createAccount);
export const financeRenameAccount = onCall(finance.renameAccount);
export const financeSetDefaultAccount = onCall(setDefaultAccount);
export const financeAddCategory = onCall(addFinanceCategory);
export const financeArchiveCategory = onCall(archiveFinanceCategory);
export const financeRestoreCategory = onCall(restoreFinanceCategory);
export const financeResolveTransaction = onCall(
  finance.resolveTransactionAttempt
);
export const financeMonthlyActivity = onCall(monthlyActivity);
export const financeOutstandingBalances = onCall(outstandingBalances);
export const financeSetExpenseBudget = onCall(setExpenseBudget);
export const accountingOverview = onCall(journalOverview);
export const accountingPeriod = onCall(journalPeriod);
export const accountingPostJournal = onCall(postJournal);
export const accountingResolveJournal = onCall(resolveJournal);
export const accountingReverseJournal = onCall(reverseJournal);
export const workspaceSubscription = onCall(readSubscription);
export const workspaceExport = onCall(exportWorkspace);
export const workspaceLifecycle = onCall(getWorkspaceLifecycle);
export const workspaceListArchived = onCall(listArchivedWorkspaces);
export const workspaceSetArchived = onCall(setWorkspaceArchived);
export const workspaceListMembers = onCall(listMembers);
export const workspaceUpdateMember = onCall(updateMember);
export const workspaceOfferOwnership = onCall(offerOwnership);
export const workspaceResolveOwnership = onCall(resolveOwnership);
export const warehouseCreate = onCall(warehouse.warehouseCreate);
export const warehouseBalances = onCall(warehouse.warehouseBalances);
export const warehouseTransfer = onCall(warehouse.warehouseTransfer);
export const financeCreateTransaction = onCall(finance.createTransaction);
export const financeInitializeCategories = onCall(finance.initializeCategories);
export const financeArchiveAccount = onCall(finance.archiveAccount);
export const financeReverseTransaction = onCall(finance.reverseTransaction);

export const workspaceCreateInvitation = onCall(invitations.createInvitation);
export const workspaceRespondToInvitation = onCall(
  invitations.respondToInvitation
);

export const customerMutate = onCall(mutateCustomer);

export const supplierMutate = onCall(mutateSupplier);

export const inventoryCreateProduct = onCall(createProduct);
export const inventoryAdjustStock = onCall(adjustStock);

export const inventoryUpdateProduct = onCall(updateProduct);
export const inventoryArchiveProduct = onCall(archiveProduct);

export const inventoryMutateCategory = onCall(mutateCategory);

import {createSale} from "./sales/sales.create";
export const salesCreate = onCall(createSale);

export const salesCancel = onCall(cancelSale);

export const salesCheckout = onCall(checkout);
export const salesResolveCheckout = onCall(resolveCheckout);

export const invoiceCreate = onCall(createInvoice);

export const invoiceVoid = onCall(voidInvoice);
export const invoiceList = onCall(listInvoices);
export const invoiceEdit = onCall(editInvoice);
export const invoiceIssue = onCall(issueInvoice);
export const employeeRoster = onCall(teamRoster);
export const employeeUpdate = onCall(teamUpdate);

export const salesReturn = onCall(returnSale);
export const salesResolveReturn = onCall(resolveSaleReturn);

export const salesConfirmRefund = onCall(confirmRefund);

export const salesPostFinance = onCall(postSalesFinance);

export const salesCollectReceivable = onCall(collectReceivable);
export const salesResolveReceivable = onCall(resolveReceivableCollection);

export const purchaseReceive = onCall(receivePurchase);
export const purchaseResolveReceipt = onCall(resolvePurchaseReceipt);
export const purchaseResolveOrder = onCall(resolvePurchaseOrder);
export const purchaseOrderCreate = onCall(createPurchaseOrder);
export const purchaseOrderCancel = onCall(cancelPurchaseOrder);

export const purchasePay = onCall(paySupplier);
export const purchaseResolveSettlement = onCall(resolvePurchaseSettlement);

export const purchaseReturn = onCall(returnPurchase);

export const purchaseCollectRefund = onCall(collectSupplierRefund);
