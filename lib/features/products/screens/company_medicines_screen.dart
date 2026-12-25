import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/models/company.dart';
import '../../../data/models/product.dart';
import '../../../shared/widgets/modern_widgets.dart';

class CompanyMedicinesScreen extends ConsumerStatefulWidget {
  const CompanyMedicinesScreen({super.key, required this.company});
  final Company company;

  @override
  ConsumerState<CompanyMedicinesScreen> createState() => _State();
}

class _State extends ConsumerState<CompanyMedicinesScreen> {
  List<Product> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await ProductDao.forCompany(widget.company.id);
    if (!mounted) return;
    setState(() {
      _items = list;
      _loading = false;
    });
  }

  Future<void> _delete(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete ${p.name}?'),
        content: const Text(
          'This medicine will be removed from your stock list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ProductDao.softDelete(p.id);
      await _load();
    }
  }

  Widget _thumb(Product p) {
    if (p.imageBase64 != null && p.imageBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(p.imageBase64!);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: 64,
            height: 64,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => NameAvatar(name: p.name, size: 64),
          ),
        );
      } catch (_) {}
    }
    return NameAvatar(name: p.name, size: 64);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(widget.company.name)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/product-form', extra: {
            'companyId': widget.company.id,
            'companyName': widget.company.name,
          });
          await _load();
        },
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Add Medicine'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.medication_outlined,
                          size: 64,
                          color: scheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No medicines under ${widget.company.name}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: () async {
                            await context.push('/product-form', extra: {
                              'companyId': widget.company.id,
                              'companyName': widget.company.name,
                            });
                            await _load();
                          },
                          icon: const Icon(Icons.add),
                          label: const Text('Add First Medicine'),
                        ),
                      ],
                    ),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.82,
                  ),
                  itemCount: _items.length,
                  itemBuilder: (context, i) {
                    final p = _items[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        await context.push('/product-detail', extra: p);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _thumb(p),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                  onPressed: () => _delete(p),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: Text(
                                p.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            Text(
                              '${Money.format(p.pricePaise)} • ${p.measure}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                                fontSize: 12.5,
                              ),
                            ),
                            Text(
                              p.stockQty > 0
                                  ? 'Stock: ${p.stockQty}'
                                  : 'Tap to set stock',
                              style: TextStyle(
                                fontSize: 11,
                                color: p.isLowStock
                                    ? Colors.red
                                    : scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}