export function creditSaleBalance(sale: FirebaseFirestore.DocumentData) {
  const total = sale.totalMinor;
  const paid = sale.receivablePaidMinor ?? 0;
  const due = sale.receivableOutstandingMinor ?? total;
  const returned = sale.receivableReturnedMinor ?? 0;
  const refunds = sale.receivableRefundMinor ?? 0;
  if ([total, paid, due, returned, refunds].some((value) =>
    !Number.isSafeInteger(value) || value < 0) ||
    returned > total || refunds > returned || refunds > paid ||
    paid - refunds !== total - returned - due) {
    return null;
  }
  return {total, paid, due, returned, refunds};
}
