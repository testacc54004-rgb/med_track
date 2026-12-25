import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../data/models/product.dart';
import '../../../services/voice_service.dart';
import '../../../shared/widgets/modern_widgets.dart';
import '../../../shared/widgets/shimmer_loading.dart';
import '../providers/product_provider.dart';

class ProductListScreen extends ConsumerStatefulWidget {
  const ProductListScreen({super.key});

  @override
  ConsumerState<ProductListScreen> createState() => _State();
}

class _State extends ConsumerState<ProductListScreen> {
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
    ref.read(productQueryProvider.notifier).state = text;
  }

  Widget _productThumb(Product p) {
    if (p.imageBase64 != null && p.imageBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(p.imageBase64!);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: 56,
            height: 56,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => NameAvatar(name: p.name, size: 56),
          ),
        );
      } catch (_) {}
    }
    return NameAvatar(
      name: p.name,
      size: 56,
      color: p.isLowStock ? AppColors.danger : AppColors.primary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(productListProvider);
    final scheme = Theme.of(context).colorScheme;
    final dateFmt = DateFormat('dd MMM yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medicines'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: 'Import CSV',
            onPressed: () async {
              await context.push('/product-import');
              ref.invalidate(productListProvider);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/product-form');
          ref.invalidate(productListProvider);
        },
        icon: const Icon(Icons.camera_alt),
        label: const Text('Add Medicine'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search medicine or barcode',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.mic_none),
                  onPressed: _voiceSearch,
                ),
              ),
              onChanged: (v) =>
                  ref.read(productQueryProvider.notifier).state = v,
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
                            Icons.medication_outlined,
                            size: 64,
                            color: scheme.primary.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No medicines yet',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tap "Add Medicine", take a photo, speak or type name.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(productListProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final p = items[i];
                      return Container(
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: p.isExpired
                                ? AppColors.danger
                                : scheme.outlineVariant.withValues(alpha: 0.4),
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(10),
                          leading: _productThumb(p),
                          title: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${Money.format(p.pricePaise)} / ${p.unit}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              if (p.mfgDate != null)
                                Text(
                                  'Mfg: ${dateFmt.format(p.mfgDate!)}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              if (p.expiryDate != null)
                                Text(
                                  'Exp: ${dateFmt.format(p.expiryDate!)}'
                                  '${p.isExpired ? ' • EXPIRED' : p.isExpiringSoon ? ' • Expiring soon' : ''}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: p.isExpired
                                        ? Colors.red
                                        : p.isExpiringSoon
                                            ? Colors.orange
                                            : scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                p.trackStock ? '${p.stockQty}' : '—',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color:
                                      p.isLowStock ? Colors.red : scheme.primary,
                                ),
                              ),
                              Text(
                                p.isLowStock ? 'LOW' : 'in stock',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.isLowStock
                                      ? Colors.red
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          onTap: () async {
                            await context.push('/product-form', extra: p);
                            ref.invalidate(productListProvider);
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