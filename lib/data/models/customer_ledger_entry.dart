class CustomerBalanceSummary {
  final String customerId;
  final int totalSalesPaise;
  final int totalPaidPaise;
  final int balancePaise;
  final DateTime? oldestUnpaidSaleDate;
  final int daysOverdue;

  const CustomerBalanceSummary({
    required this.customerId,
    required this.totalSalesPaise,
    required this.totalPaidPaise,
    required this.balancePaise,
    this.oldestUnpaidSaleDate,
    required this.daysOverdue,
  });

  bool get hasDues => balancePaise > 0;
  bool get hasAdvance => balancePaise < 0;
}

class CustomerLedgerEntry {
  final String id;
  final String type; // 'sale' | 'payment'
  final DateTime date;
  final int debitPaise; // > 0 for sale
  final int creditPaise; // > 0 for payment
  final int runningBalancePaise;
  final String description;
  final String? referenceNo;

  const CustomerLedgerEntry({
    required this.id,
    required this.type,
    required this.date,
    required this.debitPaise,
    required this.creditPaise,
    required this.runningBalancePaise,
    required this.description,
    this.referenceNo,
  });
}