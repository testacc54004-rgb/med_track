import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/local/daos/company_dao.dart';
import '../../../data/models/company.dart';
import '../../../services/admin_service.dart';
import '../../../shared/widgets/modern_widgets.dart';

final companyListProvider = FutureProvider<List<Company>>((ref) async {
  return CompanyDao.getAll();
});

class CompanyListScreen extends ConsumerWidget {
  const CompanyListScreen({super.key});

  static const List<String> _niches = [
    'Ayurvedic',
    'Pharma',
    'Grocery',
    'Personal Care',
    'General',
    'Custom / Other',
  ];

  Future<void> _addCompanyDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final customCtrl = TextEditingController();
    String selectedNiche = 'Ayurvedic';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Text(
            'Add Your Company / Brand',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Company Name *',
                    hintText: 'e.g. Patanjali, Dabur, Local Brand',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Niche / Category',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _niches.map((c) {
                    return ChoiceChip(
                      label: Text(c),
                      selected: selectedNiche == c,
                      onSelected: (_) => setSt(() => selectedNiche = c),
                    );
                  }).toList(),
                ),
                if (selectedNiche == 'Custom / Other') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: customCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Custom Niche Name *',
                      hintText: 'e.g. Homeopathy, Unani',
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                if (selectedNiche == 'Custom / Other' &&
                    customCtrl.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      final cat = selectedNiche == 'Custom / Other'
          ? customCtrl.text.trim()
          : selectedNiche;
      await CompanyDao.create(name: nameCtrl.text.trim(), category: cat);
      ref.invalidate(companyListProvider);
    }
  }

  Widget _companyLogo(Company c) {
    if (c.imageBase64 != null && c.imageBase64!.isNotEmpty) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(
            base64Decode(c.imageBase64!),
            width: 50,
            height: 50,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => NameAvatar(name: c.name, size: 50),
          ),
        );
      } catch (_) {}
    }
    return NameAvatar(name: c.name, size: 50);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listAsync = ref.watch(companyListProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Companies & Brands'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Refresh Catalog',
            onPressed: () async {
              await AdminService.syncGlobalCatalog();
              ref.invalidate(companyListProvider);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addCompanyDialog(context, ref),
        icon: const Icon(Icons.add_business),
        label: const Text('Add Company'),
      ),
      body: listAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.store_mall_directory_outlined,
                      size: 64,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No companies yet',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Add companies (Patanjali, Dabur, Cipla, etc.) first, then add medicines inside each company.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(companyListProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 90),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final c = items[i];
                return Container(
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: _companyLogo(c),
                    title: Text(
                      c.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      c.category,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!c.isGlobal)
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            tooltip: 'Delete company',
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (_) => AlertDialog(
                                  title: Text('Delete ${c.name}?'),
                                  content: const Text(
                                    'This removes the company from your list.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await CompanyDao.softDelete(c.id);
                                ref.invalidate(companyListProvider);
                              }
                            },
                          ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () async {
                      await context.push('/company-medicines', extra: c);
                      ref.invalidate(companyListProvider);
                    },
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}