import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/sync/sync_service.dart';
import '../../../services/admin_service.dart';
import '../../../services/biometric_service.dart';
import '../../../services/csv_service.dart';
import '../../../services/image_utils.dart';
import '../../../shared/widgets/modern_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/shop_profile_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editShopDialog(
    BuildContext context,
    WidgetRef ref,
    ShopProfile shop,
  ) async {
    final nameCtrl = TextEditingController(text: shop.name);
    final phoneCtrl = TextEditingController(text: shop.phone);
    final addrCtrl = TextEditingController(text: shop.address);
    final gstCtrl = TextEditingController(text: shop.gstin);
    String? imageBase64 = shop.imageBase64;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Shop Profile', style: TextStyle(fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    shop.imageBase64 != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.memory(
                              UriData.parse('data:image/jpeg;base64,$imageBase64').contentAsBytes(),
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            ),
                          )
                        : NameAvatar(name: nameCtrl.text, size: 56),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picker = ImagePicker();
                          final shot = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
                          if (shot == null) return;
                          final bytes = await shot.readAsBytes();
                          final comp = ImageUtils.compressTight(bytes);
                          if (comp.base64.isNotEmpty) setSt(() => imageBase64 = comp.base64);
                        },
                        icon: const Icon(Icons.photo, size: 18),
                        label: const Text('Shop Logo'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      await ref.read(shopProfilesProvider.notifier).updateShop(
            ShopProfile(
              id: shop.id,
              name: nameCtrl.text.trim().isEmpty ? 'My Shop' : nameCtrl.text.trim(),
              imageBase64: imageBase64,
              address: addrCtrl.text.trim(),
              phone: phoneCtrl.text.trim(),
              gstin: gstCtrl.text.trim(),
            ),
          );
    }
  }

  Future<void> _switchOrAddShop(BuildContext context, WidgetRef ref) async {
    final state = ref.read(shopProfilesProvider);
    final picked = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Switch Shop', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            ...state.shops.map(
              (s) => ListTile(
                leading: NameAvatar(name: s.name, size: 36),
                title: Text(s.name),
                trailing: s.id == state.activeShop.id
                    ? const Icon(Icons.check_circle, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.pop(ctx, s),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.add_business, color: AppColors.primary),
              title: const Text('Add New Shop', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () => Navigator.pop(ctx, 'add'),
            ),
          ],
        ),
      ),
    );

    if (picked is ShopProfile) {
      await ref.read(shopProfilesProvider.notifier).switchShop(picked.id);
    } else if (picked == 'add') {
      final nameCtrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Add Shop'),
          content: TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'Shop Name'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add'),
            ),
          ],
        ),
      );
      if (ok == true && nameCtrl.text.trim().isNotEmpty) {
        await ref.read(shopProfilesProvider.notifier).addShop(name: nameCtrl.text.trim());
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final shopState = ref.watch(shopProfilesProvider);
    final auth = ref.watch(authProvider);
    final scheme = Theme.of(context).colorScheme;
    final activeShop = shopState.activeShop;
    final hour = settings.reminderHour.toString().padLeft(2, '0');
    final minute = settings.reminderMinute.toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Clean Profile Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                activeShop.imageBase64 != null && activeShop.imageBase64!.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          UriData.parse('data:image/jpeg;base64,${activeShop.imageBase64}').contentAsBytes(),
                          width: 50,
                          height: 50,
                          fit: BoxFit.cover,
                        ),
                      )
                    : NameAvatar(name: activeShop.name, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeShop.name,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      Text(
                        auth.email ?? 'Offline user',
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => _switchOrAddShop(context, ref),
                  child: const Text('Switch Shop'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const _Label('Shop'),
          _Card(
            children: [
              ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: const Text('Edit Shop Profile'),
                subtitle: Text(activeShop.name),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () => _editShopDialog(context, ref, activeShop),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.notifications_none),
                title: const Text('Reminder Time'),
                subtitle: Text('$hour:$minute'),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: settings.reminderHour,
                      minute: settings.reminderMinute,
                    ),
                  );
                  if (picked != null) {
                    await ref.read(settingsProvider.notifier).updateReminderTime(picked.hour, picked.minute);
                  }
                },
              ),
            ],
          ),

          const SizedBox(height: 16),
          const _Label('Preferences'),
          _Card(
            children: [
              ListTile(
                leading: const Icon(Icons.dark_mode_outlined),
                title: const Text('Theme'),
                trailing: DropdownButton<ThemeMode>(
                  value: settings.themeMode,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                    DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                    DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
                  ],
                  onChanged: (v) {
                    if (v != null) ref.read(settingsProvider.notifier).updateThemeMode(v);
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.cloud_sync_outlined),
                title: const Text('Sync & Backup'),
                subtitle: const Text('Push local changes & sync catalog'),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () async {
                  if (!SyncService.canSync) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Offline mode — local data safe')),
                    );
                    return;
                  }
                  final res = await SyncService.fullSync(forceFull: true);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Synced • pushed ${res.pushed}, pulled ${res.pulled}')),
                    );
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.file_download_outlined),
                title: const Text('Export CSV'),
                subtitle: const Text('Share customer or product list'),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () async {
                  final csv = await CsvService.buildProductsCsv();
                  try {
                    await Share.share(csv, subject: 'MedTrack Export');
                  } catch (_) {}
                },
              ),
            ],
          ),

          const SizedBox(height: 16),
          const _Label('Admin'),
          _Card(
            children: [
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.primary),
                title: const Text(
                  'Admin Panel',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Global catalog & team permissions'),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () => context.push('/admin-panel'),
              ),
            ],
          ),

          const SizedBox(height: 20),
          ListTile(
            leading: const Icon(Icons.logout, color: AppColors.danger),
            title: const Text(
              'Logout',
              style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700),
            ),
            onTap: () => ref.read(authProvider.notifier).signOut(),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              '${AppConstants.appName} • v1.3',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: Column(children: children),
    );
  }
}