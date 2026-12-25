import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/local/daos/customer_dao.dart';
import '../../../data/local/daos/ledger_batch_dao.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/customer_ledger_entry.dart';
import '../../../data/sync/simple_sync.dart';

final customerQueryProvider = StateProvider<String>((ref) => '');

final customerListProvider = FutureProvider<List<Customer>>((ref) async {
  final query = ref.watch(customerQueryProvider);
  if (query.trim().isEmpty) return CustomerDao.getAll();
  return CustomerDao.search(query);
});

class CustomerWithSummary {
  final Customer customer;
  final CustomerBalanceSummary summary;

  const CustomerWithSummary({
    required this.customer,
    required this.summary,
  });
}

final customerRowsProvider =
    FutureProvider<List<CustomerWithSummary>>((ref) async {
  final query = ref.watch(customerQueryProvider);
  final list = query.trim().isEmpty
      ? await CustomerDao.getAll()
      : await CustomerDao.search(query);

  final summaries = await LedgerBatchDao.allSummaries();

  final rows = list.map((c) {
    final s = summaries[c.id] ??
        CustomerBalanceSummary(
          customerId: c.id,
          totalSalesPaise: 0,
          totalPaidPaise: 0,
          balancePaise: 0,
          oldestUnpaidSaleDate: null,
          daysOverdue: 0,
        );
    return CustomerWithSummary(customer: c, summary: s);
  }).toList();

  rows.sort((a, b) => b.summary.balancePaise.compareTo(a.summary.balancePaise));
  return rows;
});

Future<Customer> createCustomerAndSync({
  required String name,
  required String phone,
  String? address,
  String? notes,
}) async {
  final c = await CustomerDao.create(
    name: name,
    phone: phone,
    address: address,
    notes: notes,
  );
  unawaited(
    SimpleSync.pushCustomer(c.toSupabaseMap(SimpleSync.ownerId ?? '')),
  );
  return c;
}

Future<Customer> updateCustomerAndSync(
  Customer existing, {
  required String name,
  required String phone,
  String? address,
  String? notes,
}) async {
  final c = await CustomerDao.update(
    existing,
    name: name,
    phone: phone,
    address: address,
    notes: notes,
  );
  unawaited(
    SimpleSync.pushCustomer(c.toSupabaseMap(SimpleSync.ownerId ?? '')),
  );
  return c;
}