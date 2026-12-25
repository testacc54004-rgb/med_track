import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../services/voice_service.dart';
import '../../../shared/widgets/modern_widgets.dart';
import '../../../shared/widgets/shimmer_loading.dart';
import '../providers/customer_provider.dart';

class CustomerListScreen extends ConsumerStatefulWidget {
  const CustomerListScreen({super.key});

  @override
  ConsumerState<CustomerListScreen> createState() => _State();
}

class _State extends ConsumerState<CustomerListScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _voiceSearch() async {
    final text = await VoiceService.listenOnce();
    if (!mounted || text == null || text.isEmpty) return;
    _searchCtrl.text = text;
    ref.read(customerQueryProvider.notifier).state = text;
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(customerRowsProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Customers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/customer-form');
          ref.invalidate(customerRowsProvider);
        },
        icon: const Icon(Icons.person_add),
        label: const Text('Add Customer'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search by name or phone',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.mic_none),
                  onPressed: _voiceSearch,
                ),
              ),
              onChanged: (v) =>
                  ref.read(customerQueryProvider.notifier).state = v,
            ),
          ),
          Expanded(
            child: listAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.people_alt_outlined,
                            size: 64,
                            color: scheme.primary.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No customers yet',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tap "Add Customer" to start tracking udhaar.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(customerRowsProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final row = items[i];
                      final c = row.customer;
                      final s = row.summary;
                      final balance = s.balancePaise;
                      final color = balance > 0
                          ? (s.daysOverdue < 7
                              ? AppColors.dueRecent
                              : s.daysOverdue <= 30
                                  ? AppColors.dueMedium
                                  : AppColors.dueOverdue)
                          : balance < 0
                              ? AppColors.advance
                              : AppColors.success;

                      final pillText = balance > 0
                          ? 'DUE'
                          : balance < 0
                              ? 'ADVANCE'
                              : 'CLEAR';

                      return Container(
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.4),
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          leading: NameAvatar(name: c.name, size: 44, color: color),
                          title: Text(
                            c.name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.phone,
                                  size: 13,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    c.phone,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusPill(text: pillText, color: color),
                              ],
                            ),
                          ),
                          trailing: balance == 0
                              ? const Icon(Icons.chevron_right)
                              : Text(
                                  balance < 0
                                      ? Money.format(balance.abs())
                                      : Money.format(balance),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: color,
                                  ),
                                ),
                          onTap: () async {
                            await context.push('/customer-detail', extra: c);
                            ref.invalidate(customerRowsProvider);
                          },
                        ),
                      );
                    },
                  ),
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: ShimmerCardList(count: 6),
              ),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }
}