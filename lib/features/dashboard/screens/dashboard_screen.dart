import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../shared/widgets/modern_widgets.dart';
import '../../customers/providers/customer_provider.dart';
import '../../products/providers/product_provider.dart';
import '../../settings/providers/shop_profile_provider.dart';
import '../providers/dashboard_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalAsync = ref.watch(dashboardTotalPendingProvider);
    final statsAsync = ref.watch(dashboardStatsProvider);
    final shopState = ref.watch(shopProfilesProvider);
    final shop = shopState.activeShop;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.local_pharmacy, size: 18, color: scheme.primary.withValues(alpha: 0.75)),
            ),
            const SizedBox(width: 10),
            const Text('MedTrack'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => context.push('/settings'),
              child: Row(
                children: [
                  NameAvatar(name: shop.name, size: 32),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardTotalPendingProvider);
          ref.invalidate(dashboardStatsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
          children: [
            // Clean Pending Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Pending Udhaar',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  totalAsync.when(
                    data: (paise) => Text(
                      Money.format(paise),
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                    loading: () => const SizedBox(
                      height: 30,
                      width: 30,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    error: (e, _) => Text('$e'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Main Actions - Soft User-Friendly Cards
            Row(
              children: [
                Expanded(
                  child: _MainAction(
                    icon: Icons.photo_camera_outlined,
                    title: 'Sell by Photo',
                    subtitle: 'Auto bill & minus stock',
                    color: const Color(0xFFE8F1EC),
                    iconColor: AppColors.primary,
                    onTap: () async {
                      await context.push('/photo-sale');
                      ref.invalidate(dashboardTotalPendingProvider);
                      ref.invalidate(dashboardStatsProvider);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MainAction(
                    icon: Icons.add_a_photo_outlined,
                    title: 'Add Stock',
                    subtitle: 'Add medicine & photo',
                    color: const Color(0xFFEAF2FA),
                    iconColor: AppColors.info,
                    onTap: () async {
                      await context.push('/products');
                      ref.invalidate(dashboardStatsProvider);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _SmallAction(
                    icon: Icons.shopping_cart_outlined,
                    label: 'Manual Sale',
                    onTap: () => context.push('/new-sale'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SmallAction(
                    icon: Icons.person_add_outlined,
                    label: 'Customer',
                    onTap: () => context.push('/customer-form'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SmallAction(
                    icon: Icons.payments_outlined,
                    label: 'Payment',
                    onTap: () => context.push('/customers'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Soft Stats Row
            statsAsync.when(
              data: (s) => Row(
                children: [
                  Expanded(
                    child: _SoftStat(
                      label: 'Customers',
                      value: '${s.customers}',
                      icon: Icons.people_outline,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SoftStat(
                      label: 'Medicines',
                      value: '${s.products}',
                      icon: Icons.medication_outlined,
                      color: AppColors.info,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SoftStat(
                      label: 'Low Stock',
                      value: '${s.lowStock}',
                      icon: Icons.warning_amber_outlined,
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 18),

            const SectionTitle('Recent Sales'),
            const SizedBox(height: 6),
            const Text('No recent sales yet.', style: TextStyle(color: Colors.grey, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

class _MainAction extends StatelessWidget {
  const _MainAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: 26),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(fontSize: 11, color: iconColor.withValues(alpha: 0.85))),
          ],
        ),
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
        ),
        child: Column(
          children: [
            Icon(icon, color: scheme.primary, size: 20),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoftStat extends StatelessWidget {
  const _SoftStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          Text(label, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}