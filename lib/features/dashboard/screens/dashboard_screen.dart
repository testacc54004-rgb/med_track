import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/daos/customer_dao.dart';
import '../../../data/local/daos/ledger_dao.dart';
import '../../../data/models/customer.dart';
import '../../../shared/widgets/modern_widgets.dart';
import '../../../shared/widgets/shimmer_loading.dart';
import '../../customers/providers/customer_provider.dart';
import '../../payments/widgets/record_payment_sheet.dart';
import '../../products/providers/product_provider.dart';
import '../providers/dashboard_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Color _dueColor(int days) {
    if (days < 7) return AppColors.dueRecent;
    if (days <= 30) return AppColors.dueMedium;
    return AppColors.dueOverdue;
  }

  void _refreshAll(WidgetRef ref) {
    ref.invalidate(dashboardTotalPendingProvider);
    ref.invalidate(dashboardDuesProvider);
    ref.invalidate(dashboardStatsProvider);
    ref.invalidate(dashboardRecentSalesProvider);
    ref.invalidate(customerRowsProvider);
    ref.invalidate(customerListProvider);
    ref.invalidate(productListProvider);
  }

  Future<void> _recordPayment(BuildContext context, WidgetRef ref) async {
    final customers = await CustomerDao.getAll();
    if (!context.mounted) return;
    if (customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a customer first')),
      );
      return;
    }

    final picked = await showModalBottomSheet<Customer>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(8),
        children: customers
            .map(
              (c) => ListTile(
                leading: NameAvatar(name: c.name, size: 38),
                title: Text(c.name),
                subtitle: Text(c.phone),
                onTap: () => Navigator.pop(ctx, c),
              ),
            )
            .toList(),
      ),
    );
    if (picked == null || !context.mounted) return;

    final summary = await LedgerDao.getCustomerSummary(picked.id);
    if (!context.mounted) return;

    final res = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => RecordPaymentSheet(
        customer: picked,
        currentBalancePaise: summary.balancePaise,
      ),
    );
    if (res != null) _refreshAll(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalAsync = ref.watch(dashboardTotalPendingProvider);
    final duesAsync = ref.watch(dashboardDuesProvider);
    final statsAsync = ref.watch(dashboardStatsProvider);
    final recentAsync = ref.watch(dashboardRecentSalesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('MedTrack')),
      body: RefreshIndicator(
        onRefresh: () async => _refreshAll(ref),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Pending Udhaar',
                    style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  totalAsync.when(
                    data: (paise) => Text(
                      Money.format(paise),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    loading: () => const SizedBox(
                      height: 32,
                      width: 32,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    ),
                    error: (e, _) => Text('Error: $e', style: const TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 300.ms),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      await context.push('/photo-sale');
                      _refreshAll(ref);
                    },
                    child: Ink(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: AppColors.roseGradient,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.photo_camera, color: Colors.white, size: 32),
                          SizedBox(height: 8),
                          Text(
                            '📸 Sell by Photo',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Click pic → Auto Bill → Stock -',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      await context.push('/product-form');
                      _refreshAll(ref);
                    },
                    child: Ink(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: AppColors.blueGradient,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.add_a_photo, color: Colors.white, size: 32),
                          SizedBox(height: 8),
                          Text(
                            '📷 Add Stock',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Scan/Photo → Auto-fill details',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: QuickActionCard(
                    icon: Icons.add_shopping_cart,
                    label: 'Manual Sale',
                    onTap: () async {
                      await context.push('/new-sale');
                      _refreshAll(ref);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: QuickActionCard(
                    icon: Icons.person_add,
                    label: 'Add Customer',
                    onTap: () async {
                      await context.push('/customer-form');
                      _refreshAll(ref);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: QuickActionCard(
                    icon: Icons.payments,
                    label: 'Payment',
                    onTap: () => _recordPayment(context, ref),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            statsAsync.when(
              data: (s) => Row(
                children: [
                  Expanded(
                    child: GradientStatCard(
                      label: 'Customers',
                      value: '${s.customers}',
                      icon: Icons.people_alt,
                      gradient: AppColors.primaryGradient,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GradientStatCard(
                      label: 'Medicines',
                      value: '${s.products}',
                      icon: Icons.medication,
                      gradient: AppColors.blueGradient,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GradientStatCard(
                      label: 'Low stock',
                      value: '${s.lowStock}',
                      icon: Icons.warning_amber,
                      gradient: AppColors.warmGradient,
                    ),
                  ),
                ],
              ),
              loading: () => const ShimmerCardList(count: 1),
              error: (e, _) => Text('Error: $e'),
            ),
            const SizedBox(height: 20),
            const SectionTitle('Recent Sales'),
            recentAsync.when(
              data: (rows) {
                if (rows.isEmpty) {
                  return const Text('No sales yet.', style: TextStyle(color: Colors.grey));
                }
                return Column(
                  children: rows
                      .map(
                        (r) => Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: NameAvatar(name: r.customerName, size: 38),
                            title: Text(r.customerName, style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Text('${r.invoiceNo ?? ''} • ${DateFormat('dd MMM').format(r.saleDate)}'),
                            trailing: Text(
                              Money.format(r.totalPaise),
                              style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.primary),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
              loading: () => const ShimmerCardList(count: 2),
              error: (e, _) => Text('Error: $e'),
            ),
            const SizedBox(height: 16),
            const SectionTitle('Customers with Dues'),
            duesAsync.when(
              data: (rows) {
                if (rows.isEmpty) {
                  return const Text('All clear!', style: TextStyle(color: Colors.grey));
                }
                return Column(
                  children: rows.map((row) {
                    final color = _dueColor(row.summary.daysOverdue);
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: NameAvatar(name: row.customer.name, size: 42, color: color),
                        title: Text(row.customer.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('${row.summary.daysOverdue}d overdue • ${row.customer.phone}'),
                        trailing: Text(
                          Money.format(row.summary.balancePaise),
                          style: TextStyle(fontWeight: FontWeight.w900, color: color),
                        ),
                        onTap: () async {
                          await context.push('/customer-detail', extra: row.customer);
                          _refreshAll(ref);
                        },
                      ),
                    );
                  }).toList(),
                );
              },
              loading: () => const ShimmerCardList(count: 2),
              error: (e, _) => Text('Error: $e'),
            ),
          ],
        ),
      ),
    );
  }
}