import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/local/daos/company_dao.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../services/admin_service.dart';

class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _State();
}

class _State extends ConsumerState<AdminPanelScreen> {
  List<AdminMember> _members = [];
  int _globalCompanies = 0;
  int _globalMedicines = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final globalComps = await CompanyDao.getGlobalOnly();
    final allProducts = await ProductDao.getAll();
    final globalMeds = allProducts.where((p) => p.isGlobal).length;
    final mems = await AdminService.listMembers();
    if (!mounted) return;
    setState(() {
      _globalCompanies = globalComps.length;
      _globalMedicines = globalMeds;
      _members = mems;
      _loading = false;
    });
  }

  Future<void> _addMemberDialog() async {
    final emailCtrl = TextEditingController();
    String role = 'officer';
    bool upload = true;
    bool edit = true;
    bool del = false;
    bool manage = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Add Team Member',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const ['officer', 'viewer', 'super_admin']
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) => setSt(() => role = v ?? 'officer'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Upload catalog'),
                  value: upload,
                  onChanged: (v) => setSt(() => upload = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Edit catalog'),
                  value: edit,
                  onChanged: (v) => setSt(() => edit = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Delete catalog'),
                  value: del,
                  onChanged: (v) => setSt(() => del = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Manage members'),
                  value: manage,
                  onChanged: (v) => setSt(() => manage = v),
                ),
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
                if (emailCtrl.text.trim().isNotEmpty) Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && emailCtrl.text.trim().isNotEmpty) {
      await AdminService.upsertMember(
        email: emailCtrl.text,
        role: role,
        canUploadGlobal: upload,
        canEditGlobal: edit,
        canDeleteGlobal: del,
        canManageMembers: manage,
      );
      if (!mounted) return;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSuper = AdminService.isSuperAdmin;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Sync Cloud Catalog',
            onPressed: () async {
              final n = await AdminService.syncGlobalCatalog();
              if (!mounted) return;
              await _load();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Synced $n global items')),
              );
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          icon: Icons.business_outlined,
                          label: 'Companies',
                          value: '$_globalCompanies',
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          icon: Icons.medication_outlined,
                          label: 'Medicines',
                          value: '$_globalMedicines',
                          color: AppColors.info,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          icon: Icons.group_outlined,
                          label: 'Members',
                          value: '${_members.length}',
                          color: AppColors.warning,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.public, color: AppColors.primary),
                          title: const Text(
                            'Global Companies',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text('Add, edit, logos & medicines'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await context.push('/admin-global-companies');
                            if (!mounted) return;
                            await _load();
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(
                            Icons.cloud_download_outlined,
                            color: AppColors.info,
                          ),
                          title: const Text(
                            'Sync Global Catalog',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text('Update catalog from cloud'),
                          trailing: const Icon(Icons.refresh),
                          onTap: () async {
                            final n = await AdminService.syncGlobalCatalog();
                            if (!mounted) return;
                            await _load();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Synced $n items')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Team Access',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      if (isSuper)
                        TextButton.icon(
                          onPressed: _addMemberDialog,
                          icon: const Icon(Icons.person_add, size: 18),
                          label: const Text('Add'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_members.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'No officers added. Only ${AdminService.superAdminEmail} has admin access.',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                      ),
                    )
                  else
                    ..._members.map(
                      (m) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.45),
                          ),
                        ),
                        child: ListTile(
                          title: Text(
                            m.email,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            '${m.role} • Upload:${m.canUploadGlobal ? 'Yes' : 'No'} Edit:${m.canEditGlobal ? 'Yes' : 'No'}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          trailing: isSuper && m.email != AdminService.superAdminEmail
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                  onPressed: () async {
                                    await AdminService.removeMember(m.email);
                                    if (!mounted) return;
                                    await _load();
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}