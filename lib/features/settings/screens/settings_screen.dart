import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/sync/sync_service.dart';
import '../../../services/admin_service.dart';
import '../../../services/biometric_service.dart';
import '../../../services/csv_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/settings_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editShopProfile(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
  ) async {
    final nameCtrl = TextEditingController(text: settings.shopName);
    final addrCtrl = TextEditingController(text: settings.shopAddress);
    final phoneCtrl = TextEditingController(text: settings.shopPhone);
    final gstCtrl = TextEditingController(text: settings.shopGstin);

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Shop Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Shop Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: addrCtrl,
                decoration: const InputDecoration(labelText: 'Address'),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: gstCtrl,
                decoration: const InputDecoration(labelText: 'GSTIN (optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      await ref.read(settingsProvider.notifier).updateShopProfile(
            name: nameCtrl.text,
            address: addrCtrl.text,
            phone: phoneCtrl.text,
            gstin: gstCtrl.text,
          );
    }
  }

  Future<void> _pickReminderTime(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: settings.reminderHour,
        minute: settings.reminderMinute,
      ),
    );
    if (picked != null) {
      await ref
          .read(settingsProvider.notifier)
          .updateReminderTime(picked.hour, picked.minute);
    }
  }

  Future<void> _editLowStock(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
  ) async {
    final ctrl = TextEditingController(text: '${settings.lowStockThreshold}');
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Low Stock Threshold'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Units'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      final n = int.tryParse(ctrl.text.trim()) ?? 5;
      await ref.read(settingsProvider.notifier).updateLowStockThreshold(n);
    }
  }

  Future<void> _toggleBiometric(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    if (value) {
      final available = await BiometricService.isAvailable();
      if (!available) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Biometrics not available on this device'),
            ),
          );
        }
        return;
      }
      final ok = await BiometricService.authenticate();
      if (!ok) return;
    }
    await ref.read(settingsProvider.notifier).updateBiometricEnabled(value);
  }

  Future<void> _exportData(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.people),
              title: const Text('Customer Ledger CSV'),
              subtitle: const Text('Balances for all customers'),
              onTap: () => Navigator.pop(context, 'customers'),
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2),
              title: const Text('Products CSV'),
              subtitle: const Text('Current stock & prices'),
              onTap: () => Navigator.pop(context, 'products'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;

    final csv = choice == 'customers'
        ? await CsvService.buildCustomerLedgerCsv()
        : await CsvService.buildProductsCsv();

    try {
      await Share.share(csv, subject: 'MedTrack Data Export');
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not share CSV')),
        );
      }
    }
  }

  Future<void> _forceSync(BuildContext context, WidgetRef ref) async {
    if (!SyncService.canSync) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not signed in to Supabase — running offline'),
        ),
      );
      return;
    }
    final result = await SyncService.fullSync(forceFull: true);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sync done • pushed ${result.pushed}, pulled ${result.pulled}',
          ),
        ),
      );
    }
  }

  Future<void> _syncGlobalCatalog(BuildContext context) async {
    if (!SyncService.canSync) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connect to internet to pull global catalog'),
        ),
      );
      return;
    }
    final count = await AdminService.syncGlobalCatalog();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Global catalog synced: $count companies/medicines'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final scheme = Theme.of(context).colorScheme;
    final auth = ref.watch(authProvider);
    final isSuperAdmin = AdminService.isSuperAdmin;
    final currentEmail = auth.email ?? 'Offline user';

    final hour = settings.reminderHour.toString().padLeft(2, '0');
    final minute = settings.reminderMinute.toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Account / Admin header card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: isSuperAdmin
                  ? AppColors.primaryGradient
                  : null,
              color: isSuperAdmin
                  ? null
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(18),
              border: isSuperAdmin
                  ? null
                  : Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: isSuperAdmin
                      ? Colors.white.withValues(alpha: 0.22)
                      : scheme.primaryContainer,
                  child: Icon(
                    isSuperAdmin ? Icons.verified_user : Icons.store,
                    color: isSuperAdmin ? Colors.white : scheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.shopName,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: isSuperAdmin ? Colors.white : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currentEmail,
                        style: TextStyle(
                          fontSize: 12,
                          color: isSuperAdmin
                              ? Colors.white70
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      if (isSuperAdmin)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            'Super Admin • msah5309@gmail.com',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          const _SectionLabel('Shop & Billing'),
          ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: const Text('Shop Profile'),
            subtitle: Text(
              '${settings.shopName}${settings.shopPhone.isNotEmpty ? ' • ${settings.shopPhone}' : ''}',
            ),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => _editShopProfile(context, ref, settings),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Default Reminder Time'),
            subtitle: Text('$hour:$minute (auto follow-ups 7, 14, 21, 28 days)'),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => _pickReminderTime(context, ref, settings),
          ),
          ListTile(
            leading: const Icon(Icons.inventory_outlined),
            title: const Text('Low Stock Threshold'),
            subtitle: Text('Default: ${settings.lowStockThreshold} units'),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => _editLowStock(context, ref, settings),
          ),

          const SizedBox(height: 12),
          const _SectionLabel('App & Security'),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Theme'),
            subtitle: Text(settings.themeMode.name.toUpperCase()),
            trailing: DropdownButton<ThemeMode>(
              value: settings.themeMode,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
              ],
              onChanged: (v) {
                if (v != null) {
                  ref.read(settingsProvider.notifier).updateThemeMode(v);
                }
              },
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.fingerprint),
            title: const Text('Biometric Unlock'),
            subtitle: const Text('Use fingerprint / face to reopen'),
            value: settings.biometricEnabled,
            onChanged: (v) => _toggleBiometric(context, ref, v),
          ),

          const SizedBox(height: 12),
          const _SectionLabel('Cloud & Catalog'),
          ListTile(
            leading: const Icon(Icons.public),
            title: const Text('Sync Global Catalog'),
            subtitle: const Text('Pull admin-uploaded companies & medicines'),
            trailing: const Icon(Icons.cloud_download_outlined, size: 20),
            onTap: () => _syncGlobalCatalog(context),
          ),
          ListTile(
            leading: const Icon(Icons.cloud_sync_outlined),
            title: const Text('Force Sync Local Data'),
            subtitle: Text(
              auth.offlineMode
                  ? 'Offline mode (sign in for cloud sync)'
                  : 'Push queued changes & pull cloud updates',
            ),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => _forceSync(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Export Data (CSV)'),
            subtitle: const Text('Share customer balances or products list'),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => _exportData(context),
          ),

          const SizedBox(height: 12),
          const _SectionLabel('Administration'),
          Container(
            decoration: BoxDecoration(
              color: isSuperAdmin
                  ? AppColors.primary.withValues(alpha: 0.08)
                  : scheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSuperAdmin
                    ? AppColors.primary.withValues(alpha: 0.4)
                    : scheme.outlineVariant,
              ),
            ),
            child: ListTile(
              leading: Icon(
                Icons.admin_panel_settings,
                color: isSuperAdmin ? AppColors.primary : scheme.onSurfaceVariant,
              ),
              title: const Text(
                'Admin Panel (Global Catalog)',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Upload global companies & medicines • Officer permissions',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/admin-panel'),
            ),
          ),

          const SizedBox(height: 20),
          const Divider(height: 24),
          ListTile(
            leading: Icon(Icons.logout, color: scheme.error),
            title: Text(
              'Logout',
              style: TextStyle(
                color: scheme.error,
                fontWeight: FontWeight.w800,
              ),
            ),
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Logout?'),
                  content: const Text(
                    'Your local shop data stays safe on this phone. You will need internet to sign back into cloud sync.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await ref.read(authProvider.notifier).signOut();
              }
            },
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '${AppConstants.appName} • Offline-first v1.2',
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6, top: 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}