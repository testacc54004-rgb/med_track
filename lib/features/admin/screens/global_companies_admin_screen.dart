import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/local/daos/company_dao.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/models/company.dart';
import '../../../services/admin_service.dart';
import '../../../services/image_utils.dart';
import '../../../shared/widgets/modern_widgets.dart';

class GlobalCompaniesAdminScreen extends ConsumerStatefulWidget {
  const GlobalCompaniesAdminScreen({super.key});

  @override
  ConsumerState<GlobalCompaniesAdminScreen> createState() => _State();
}

class _State extends ConsumerState<GlobalCompaniesAdminScreen> {
  List<Company> _companies = [];
  Map<String, int> _medCounts = {};
  bool _loading = true;

  static const List<String> _standardNiches = [
    'Ayurvedic',
    'Pharma',
    'Grocery',
    'Personal Care',
    'General',
    'Custom / Other',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final comps = await CompanyDao.getGlobalOnly();
    final allProds = await ProductDao.getAll();

    final counts = <String, int>{};
    for (final p in allProds) {
      if (p.companyId != null && p.isGlobal) {
        counts[p.companyId!] = (counts[p.companyId!] ?? 0) + 1;
      }
    }

    if (!mounted) return;
    setState(() {
      _companies = comps;
      _medCounts = counts;
      _loading = false;
    });
  }

  Future<String?> _pickCompressedLogo({required bool camera}) async {
    final picker = ImagePicker();
    final shot = await picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 80,
    );
    if (shot == null) return null;
    final bytes = await shot.readAsBytes();
    final comp = ImageUtils.compressTight(bytes);
    return comp.base64.isEmpty ? null : comp.base64;
  }

  Future<void> _openCompanyFormDialog({Company? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    String selectedNiche = existing?.category ?? 'Ayurvedic';
    final customNicheCtrl = TextEditingController();
    String? logoBase64 = existing?.imageBase64;

    if (!_standardNiches.contains(selectedNiche)) {
      selectedNiche = 'Custom / Other';
      customNicheCtrl.text = existing?.category ?? '';
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          Widget logoPreview;
          if (logoBase64 != null && logoBase64!.isNotEmpty) {
            try {
              logoPreview = ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  base64Decode(logoBase64!),
                  width: 76,
                  height: 76,
                  fit: BoxFit.cover,
                ),
              );
            } catch (_) {
              logoPreview = NameAvatar(name: nameCtrl.text, size: 76);
            }
          } else {
            logoPreview = NameAvatar(name: nameCtrl.text, size: 76);
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Text(
              existing == null ? 'Add Global Company' : 'Edit Global Company',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      logoPreview,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Company Logo',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      final b64 = await _pickCompressedLogo(
                                        camera: true,
                                      );
                                      if (b64 != null) {
                                        setSt(() => logoBase64 = b64);
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.camera_alt,
                                      size: 16,
                                    ),
                                    label: const Text('Camera'),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      final b64 = await _pickCompressedLogo(
                                        camera: false,
                                      );
                                      if (b64 != null) {
                                        setSt(() => logoBase64 = b64);
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.photo_library,
                                      size: 16,
                                    ),
                                    label: const Text('Gallery'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Company Name *',
                      hintText: 'e.g. Patanjali, Dabur, Cipla',
                    ),
                    onChanged: (_) => setSt(() {}),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Shop Niche / Category',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _standardNiches.map((n) {
                      final selected = selectedNiche == n;
                      return ChoiceChip(
                        label: Text(n),
                        selected: selected,
                        onSelected: (_) => setSt(() => selectedNiche = n),
                      );
                    }).toList(),
                  ),
                  if (selectedNiche == 'Custom / Other') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customNicheCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Custom Niche Name *',
                        hintText: 'e.g. Homeopathy, Unani, Veterinary',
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
                      customNicheCtrl.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: Text(existing == null ? 'Upload' : 'Update'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true && mounted) {
      final finalCategory = selectedNiche == 'Custom / Other'
          ? customNicheCtrl.text.trim()
          : selectedNiche;

      if (existing == null) {
        await AdminService.uploadGlobalCompany(
          name: nameCtrl.text.trim(),
          category: finalCategory,
          imageBase64: logoBase64,
        );
      } else {
        await AdminService.updateGlobalCompany(
          existing,
          name: nameCtrl.text.trim(),
          category: finalCategory,
          imageBase64: logoBase64,
        );
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? 'Global company uploaded'
                  : 'Global company updated',
            ),
          ),
        );
      }
    }
  }

  Future<void> _changeLogoDirect(Company c) async {
    final b64 = await _pickCompressedLogo(camera: false);
    if (b64 == null || !mounted) return;
    await AdminService.updateGlobalCompany(
      c,
      name: c.name,
      category: c.category,
      imageBase64: b64,
    );
    await _load();
  }

  Future<void> _deleteCompany(Company c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete ${c.name}?'),
        content: const Text(
          'This removes the company and its global medicines for all users on next sync.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete Global'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await AdminService.deleteGlobalCompany(c.id);
      await _load();
    }
  }

  Widget _logoWidget(Company c) {
    if (c.imageBase64 != null && c.imageBase64!.isNotEmpty) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(
            base64Decode(c.imageBase64!),
            width: 54,
            height: 54,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => NameAvatar(name: c.name, size: 54),
          ),
        );
      } catch (_) {}
    }
    return NameAvatar(name: c.name, size: 54);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Global Companies')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCompanyFormDialog(),
        icon: const Icon(Icons.add_business),
        label: const Text('Add Company'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _companies.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.business_center_outlined,
                          size: 64,
                          color: scheme.primary,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No Global Companies Yet',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Upload companies (Patanjali, Dabur, Cipla...) so all shopkeepers get them automatically.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => _openCompanyFormDialog(),
                          icon: const Icon(Icons.add),
                          label: const Text('Add First Global Company'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
                  itemCount: _companies.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final c = _companies[i];
                    final medCount = _medCounts[c.id] ?? 0;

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
                        leading: _logoWidget(c),
                        title: Text(
                          c.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  c.category,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$medCount medicines',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        trailing: PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert),
                          onSelected: (action) async {
                            if (action == 'edit') {
                              await _openCompanyFormDialog(existing: c);
                            } else if (action == 'logo') {
                              await _changeLogoDirect(c);
                            } else if (action == 'medicines') {
                              await context.push(
                                '/admin-company-medicines',
                                extra: c,
                              );
                              await _load();
                            } else if (action == 'delete') {
                              await _deleteCompany(c);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'medicines',
                              child: Row(
                                children: [
                                  Icon(Icons.medication_outlined, size: 20),
                                  SizedBox(width: 8),
                                  Text('Manage Medicines'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 20),
                                  SizedBox(width: 8),
                                  Text('Edit Name / Niche'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'logo',
                              child: Row(
                                children: [
                                  Icon(Icons.photo_library_outlined, size: 20),
                                  SizedBox(width: 8),
                                  Text('Change Logo'),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                    color: Colors.red,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Delete Global',
                                    style: TextStyle(color: Colors.red),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        onTap: () async {
                          await context.push(
                            '/admin-company-medicines',
                            extra: c,
                          );
                          await _load();
                        },
                      ),
                    );
                  },
                ),
    );
  }
}