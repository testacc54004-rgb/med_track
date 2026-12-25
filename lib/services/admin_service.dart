import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';
import '../data/local/daos/company_dao.dart';
import '../data/local/daos/product_dao.dart';
import '../data/models/company.dart';
import '../data/models/product.dart';
import '../data/sync/sync_service.dart';
import 'auth_service.dart';

class AdminMember {
  final String email;
  final String role;
  final bool canUploadGlobal;
  final bool canEditGlobal;
  final bool canDeleteGlobal;
  final bool canManageMembers;

  const AdminMember({
    required this.email,
    required this.role,
    required this.canUploadGlobal,
    required this.canEditGlobal,
    required this.canDeleteGlobal,
    required this.canManageMembers,
  });

  factory AdminMember.fromMap(Map<String, dynamic> m) => AdminMember(
        email: (m['email'] ?? '') as String,
        role: (m['role'] ?? 'officer') as String,
        canUploadGlobal: m['can_upload_global'] == true,
        canEditGlobal: m['can_edit_global'] == true,
        canDeleteGlobal: m['can_delete_global'] == true,
        canManageMembers: m['can_manage_members'] == true,
      );
}

class AdminService {
  AdminService._();

  static const String superAdminEmail = 'msah5309@gmail.com';

  static String? get currentEmail =>
      Supabase.instance.client.auth.currentUser?.email;

  static bool get isSuperAdmin =>
      AuthService.isAdminEmail(AppConfig.adminEmail);

  static Future<AdminMember?> getMyAdminRole() async {
    if (isSuperAdmin) {
      return const AdminMember(
        email: superAdminEmail,
        role: 'super_admin',
        canUploadGlobal: true,
        canEditGlobal: true,
        canDeleteGlobal: true,
        canManageMembers: true,
      );
    }

    final email = await AuthService.getSavedEmail();
    if (email == null || !SyncService.canSync) return null;

    try {
      final rows = await Supabase.instance.client
          .from('admin_members')
          .select()
          .eq('email', email.toLowerCase())
          .limit(1);
      if ((rows as List).isEmpty) return null;
      return AdminMember.fromMap(rows.first as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<List<AdminMember>> listMembers() async {
    if (!SyncService.canSync) return [];
    try {
      final rows = await Supabase.instance.client
          .from('admin_members')
          .select()
          .order('email');
      return (rows as List)
          .map((e) => AdminMember.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> upsertMember({
    required String email,
    required String role,
    required bool canUploadGlobal,
    required bool canEditGlobal,
    required bool canDeleteGlobal,
    required bool canManageMembers,
  }) async {
    if (!SyncService.canSync) return;
    await Supabase.instance.client.from('admin_members').upsert({
      'email': email.trim().toLowerCase(),
      'role': role,
      'can_upload_global': canUploadGlobal,
      'can_edit_global': canEditGlobal,
      'can_delete_global': canDeleteGlobal,
      'can_manage_members': canManageMembers,
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'email');
  }

  static Future<void> removeMember(String email) async {
    if (!SyncService.canSync) return;
    await Supabase.instance.client
        .from('admin_members')
        .delete()
        .eq('email', email);
  }

  /// Uploads a Company as global (visible to every user).
  static Future<Company> uploadGlobalCompany({
    required String name,
    required String category,
    String? imageBase64,
  }) async {
    final ownerId = SyncService.ownerId ?? '';
    final c = await CompanyDao.create(
      name: name,
      category: category,
      imageBase64: imageBase64,
      isGlobal: true,
      ownerId: ownerId,
    );
    if (SyncService.canSync) {
      await Supabase.instance.client
          .from('companies')
          .upsert(c.toSupabaseMap(ownerId));
    }
    return c;
  }

  /// Updates a Global Company (name, category/niche, logo).
  static Future<Company> updateGlobalCompany(
    Company existing, {
    required String name,
    required String category,
    String? imageBase64,
  }) async {
    final ownerId = SyncService.ownerId ?? existing.ownerId ?? '';
    final updated = await CompanyDao.update(
      existing,
      name: name,
      category: category,
      imageBase64: imageBase64,
    );
    if (SyncService.canSync) {
      await Supabase.instance.client
          .from('companies')
          .upsert(updated.toSupabaseMap(ownerId));
    }
    return updated;
  }

  /// Deletes a Global Company from local + cloud so users lose it on sync.
  static Future<void> deleteGlobalCompany(String companyId) async {
    await CompanyDao.softDelete(companyId);

    // Also soft-delete its global medicines locally
    final meds = await ProductDao.forCompany(companyId);
    for (final m in meds) {
      if (m.isGlobal) {
        await ProductDao.softDelete(m.id);
      }
    }

    if (SyncService.canSync) {
      final nowIso = DateTime.now().toIso8601String();
      try {
        await Supabase.instance.client.from('companies').update({
          'deleted_at': nowIso,
          'updated_at': nowIso,
        }).eq('id', companyId);

        await Supabase.instance.client.from('products').update({
          'deleted_at': nowIso,
          'updated_at': nowIso,
        }).eq('company_id', companyId).eq('is_global', true);
      } catch (_) {}
    }
  }

  /// Uploads a Global Medicine.
  static Future<Product> uploadGlobalMedicine({
    required String companyId,
    required String companyName,
    required String name,
    required String unit,
    required String measure,
    required int pricePaise,
    required String dateSystem,
    String? mfgDate,
    String? expiryDate,
    String? remark,
    String? imageBase64,
    String? visualHash,
    String? keywords,
  }) async {
    final ownerId = SyncService.ownerId ?? '';
    final p = await ProductDao.create(
      companyId: companyId,
      companyName: companyName,
      name: name,
      unit: unit,
      measure: measure,
      pricePaise: pricePaise,
      stockQty: 0,
      lowStockThreshold: 5,
      trackStock: false,
      dateSystem: dateSystem,
      mfgDate: mfgDate,
      expiryDate: expiryDate,
      remark: remark,
      imageBase64: imageBase64,
      visualHash: visualHash,
      keywords: keywords ?? '$companyName $name',
      isGlobal: true,
      logInitialStock: false,
    );
    if (SyncService.canSync) {
      await Supabase.instance.client
          .from('products')
          .upsert(p.toSupabaseMap(ownerId));
    }
    return p;
  }

  static Future<Product> updateGlobalMedicine(
    Product existing, {
    required String companyId,
    required String companyName,
    required String name,
    required String measure,
    required int pricePaise,
    String? imageBase64,
    String? remark,
  }) async {
    final ownerId = SyncService.ownerId ?? '';
    final updated = await ProductDao.update(
      existing,
      companyId: companyId,
      companyName: companyName,
      name: name,
      unit: measure,
      measure: measure,
      pricePaise: pricePaise,
      stockQty: existing.stockQty,
      lowStockThreshold: existing.lowStockThreshold,
      trackStock: false,
      imageBase64: imageBase64,
      remark: remark,
      keywords: '$companyName $name',
    );
    if (SyncService.canSync) {
      await Supabase.instance.client
          .from('products')
          .upsert(updated.toSupabaseMap(ownerId));
    }
    return updated;
  }

  static Future<void> deleteGlobalMedicine(String productId) async {
    await ProductDao.softDelete(productId);
    if (SyncService.canSync) {
      final nowIso = DateTime.now().toIso8601String();
      try {
        await Supabase.instance.client.from('products').update({
          'deleted_at': nowIso,
          'updated_at': nowIso,
        }).eq('id', productId);
      } catch (_) {}
    }
  }

  /// Pulls global companies & global medicines from Supabase into local SQLite.
  static Future<int> syncGlobalCatalog() async {
    if (!SyncService.canSync) return 0;
    final client = Supabase.instance.client;
    int count = 0;

    final cloudCompanyIds = <String>{};
    final cloudProductIds = <String>{};

    try {
      final compRows = await client
          .from('companies')
          .select()
          .eq('is_global', true)
          .filter('deleted_at', 'is', null);

      for (final raw in (compRows as List)) {
        final m = raw as Map<String, dynamic>;
        final id = m['id'] as String;
        cloudCompanyIds.add(id);
        final c = Company(
          id: id,
          ownerId: m['owner_id'] as String?,
          name: (m['name'] ?? '') as String,
          category: (m['category'] ?? 'General') as String,
          imageBase64: m['image_base64'] as String?,
          isGlobal: true,
          createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ??
              DateTime.now(),
          updatedAt: DateTime.tryParse(m['updated_at']?.toString() ?? '') ??
              DateTime.now(),
        );
        await CompanyDao.upsert(c);
        count++;
      }

      // Remove local global companies that were deleted on cloud
      final localGlobal = await CompanyDao.getGlobalOnly();
      for (final lc in localGlobal) {
        if (!cloudCompanyIds.contains(lc.id)) {
          await CompanyDao.softDelete(lc.id);
        }
      }
    } catch (_) {}

    try {
      final prodRows = await client
          .from('products')
          .select()
          .eq('is_global', true)
          .filter('deleted_at', 'is', null);

      for (final raw in (prodRows as List)) {
        final m = raw as Map<String, dynamic>;
        final id = m['id'] as String;
        cloudProductIds.add(id);
        final p = Product(
          id: id,
          companyId: m['company_id'] as String?,
          companyName: m['company_name'] as String?,
          name: (m['name'] ?? '') as String,
          unit: (m['unit'] ?? 'pack') as String,
          measure: (m['measure'] ?? 'box') as String,
          pricePaise: (m['price_paise'] as num?)?.toInt() ?? 0,
          stockQty: 0,
          lowStockThreshold: 5,
          trackStock: false,
          barcode: m['barcode'] as String?,
          imageBase64: m['image_base64'] as String?,
          dateSystem: (m['date_system'] ?? 'AD') as String,
          mfgDate: m['mfg_date'] as String?,
          expiryDate: m['expiry_date'] as String?,
          remark: m['remark'] as String?,
          rack: m['rack'] as String?,
          col: m['col'] as String?,
          visualHash: m['visual_hash'] as String?,
          keywords: m['keywords'] as String?,
          isGlobal: true,
          createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ??
              DateTime.now(),
          updatedAt: DateTime.tryParse(m['updated_at']?.toString() ?? '') ??
              DateTime.now(),
        );
        await ProductDao.upsert(p);
        count++;
      }
    } catch (_) {}

    return count;
  }
}