import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/validators.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/models/company.dart';
import '../../../data/models/product.dart';
import '../../../services/admin_service.dart';
import '../../../services/image_utils.dart';
import '../../../shared/widgets/modern_widgets.dart';

class GlobalCompanyMedicinesAdminScreen extends ConsumerStatefulWidget {
  const GlobalCompanyMedicinesAdminScreen({super.key, required this.company});
  final Company company;

  @override
  ConsumerState<GlobalCompanyMedicinesAdminScreen> createState() => _State();
}

class _State extends ConsumerState<GlobalCompanyMedicinesAdminScreen> {
  List<Product> _items = [];
  bool _loading = true;

  static const _measures = [
    'box',
    'bottle',
    'capsule',
    'tablet',
    'strip',
    'pack',
    'individual',
    'tube',
    'ml',
    'gram',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await ProductDao.forCompany(widget.company.id);
    final globals = list.where((p) => p.isGlobal).toList();
    if (!mounted) return;
    setState(() {
      _items = globals;
      _loading = false;
    });
  }

  Future<String?> _pickCompressedImage() async {
    final picker = ImagePicker();
    final shot = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (shot == null) return null;
    final bytes = await shot.readAsBytes();
    final comp = ImageUtils.compressTight(bytes);
    return comp.base64.isEmpty ? null : comp.base64;
  }

  Future<void> _openMedicineDialog({Product? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null && existing.pricePaise > 0
          ? Money.formatPlain(existing.pricePaise)
          : '',
    );
    final remarkCtrl = TextEditingController(text: existing?.remark ?? '');
    String measure = existing?.measure ?? 'box';
    String? imageBase64 = existing?.imageBase64;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          Widget imgPreview;
          if (imageBase64 != null && imageBase64!.isNotEmpty) {
            try {
              imgPreview = ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(
                  base64Decode(imageBase64!),
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              );
            } catch (_) {
              imgPreview = NameAvatar(name: nameCtrl.text, size: 72);
            }
          } else {
            imgPreview = NameAvatar(name: nameCtrl.text, size: 72);
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Text(
              existing == null ? 'Add Global Medicine' : 'Edit Global Medicine',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        imgPreview,
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final b64 = await _pickCompressedImage();
                              if (b64 != null) {
                                setSt(() => imageBase64 = b64);
                              }
                            },
                            icon: const Icon(Icons.photo_library, size: 18),
                            label: const Text('Upload Photo'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Medicine Name *',
                      ),
                      validator: Validators.name,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'MRP / Price (₹) *',
                        prefixText: '₹ ',
                      ),
                      validator: Validators.price,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: measure,
                      decoration: const InputDecoration(labelText: 'Measure'),
                      items: _measures
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                      onChanged: (v) => setSt(() => measure = v ?? 'box'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: remarkCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Usage Remark (optional)',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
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
      final pricePaise = Money.fromRupeesString(priceCtrl.text);
      final remark = remarkCtrl.text.trim();

      if (existing == null) {
        await AdminService.uploadGlobalMedicine(
          companyId: widget.company.id,
          companyName: widget.company.name,
          name: nameCtrl.text.trim(),
          unit: measure,
          measure: measure,
          pricePaise: pricePaise,
          dateSystem: 'AD',
          remark: remark.isEmpty ? null : remark,
          imageBase64: imageBase64,
          keywords: '${widget.company.name} ${nameCtrl.text.trim()}',
        );
      } else {
        await AdminService.updateGlobalMedicine(
          existing,
          companyId: widget.company.id,
          companyName: widget.company.name,
          name: nameCtrl.text.trim(),
          measure: measure,
          pricePaise: pricePaise,
          imageBase64: imageBase64,
          remark: remark.isEmpty ? null : remark,
        );
      }

      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Global medicine saved')),
        );
      }
    }
  }

  Future<void> _deleteMedicine(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete ${p.name}?'),
        content: const Text('Removes this global medicine for all users.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await AdminService.deleteGlobalMedicine(p.id);
      await _load();
    }
  }

  Widget _thumb(Product p) {
    if (p.imageBase64 != null && p.imageBase64!.isNotEmpty) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            base64Decode(p.imageBase64!),
            width: 54,
            height: 54,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => NameAvatar(name: p.name, size: 54),
          ),
        );
      } catch (_) {}
    }
    return NameAvatar(name: p.name, size: 54);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text('${widget.company.name} • Global Meds')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openMedicineDialog(),
        icon: const Icon(Icons.add),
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
                          'No global medicines under ${widget.company.name}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => _openMedicineDialog(),
                          icon: const Icon(Icons.add),
                          label: const Text('Add First Medicine'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final p = _items[i];
                    return Container(
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(10),
                        leading: _thumb(p),
                        title: Text(
                          p.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${Money.format(p.pricePaise)} • ${p.measure}',
                        ),
                        trailing: PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert),
                          onSelected: (a) {
                            if (a == 'edit') {
                              _openMedicineDialog(existing: p);
                            } else if (a == 'delete') {
                              _deleteMedicine(p);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit Medicine'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                'Delete',
                                style: TextStyle(color: Colors.red),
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