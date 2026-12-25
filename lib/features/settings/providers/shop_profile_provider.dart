import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/app_database.dart';

class ShopProfile {
  final String id;
  final String name;
  final String? imageBase64;
  final String address;
  final String phone;
  final String gstin;

  const ShopProfile({
    required this.id,
    required this.name,
    this.imageBase64,
    this.address = '',
    this.phone = '',
    this.gstin = '',
  });

  factory ShopProfile.fromMap(Map<String, dynamic> m) => ShopProfile(
        id: m['id'] as String,
        name: (m['name'] ?? 'My Shop') as String,
        imageBase64: m['image_base64'] as String?,
        address: (m['address'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        gstin: (m['gstin'] ?? '') as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'image_base64': imageBase64,
        'address': address,
        'phone': phone,
        'gstin': gstin,
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      };
}

class ShopProfilesState {
  final List<ShopProfile> shops;
  final ShopProfile activeShop;

  const ShopProfilesState({
    required this.shops,
    required this.activeShop,
  });
}

class ShopProfilesNotifier extends StateNotifier<ShopProfilesState> {
  ShopProfilesNotifier()
      : super(
          const ShopProfilesState(
            shops: [],
            activeShop: ShopProfile(id: 'default', name: 'MedTrack Ayurvedic Shop'),
          ),
        ) {
    _load();
  }

  static const _kActiveShop = 'active_shop_id';
  static const _uuid = Uuid();

  Future<void> _load() async {
    try {
      final db = await AppDatabase.instance;
      final rows = await db.query('shops', orderBy: 'created_at ASC');
      final shops = rows.map(ShopProfile.fromMap).toList();
      final prefs = await SharedPreferences.getInstance();
      final activeId = prefs.getString(_kActiveShop);

      if (shops.isEmpty) {
        final def = ShopProfile(
          id: _uuid.v4(),
          name: 'MedTrack Ayurvedic Shop',
        );
        await db.insert('shops', def.toMap());
        await prefs.setString(_kActiveShop, def.id);
        if (!mounted) return;
        state = ShopProfilesState(shops: [def], activeShop: def);
        return;
      }

      ShopProfile active = shops.first;
      if (activeId != null) {
        active = shops.firstWhere(
          (s) => s.id == activeId,
          orElse: () => shops.first,
        );
      }
      if (!mounted) return;
      state = ShopProfilesState(shops: shops, activeShop: active);
    } catch (_) {}
  }

  Future<void> switchShop(String shopId) async {
    final found = state.shops.where((s) => s.id == shopId).toList();
    if (found.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveShop, shopId);
    state = ShopProfilesState(shops: state.shops, activeShop: found.first);
  }

  Future<void> addShop({
    required String name,
    String? imageBase64,
    String address = '',
    String phone = '',
    String gstin = '',
  }) async {
    final shop = ShopProfile(
      id: _uuid.v4(),
      name: name.trim().isEmpty ? 'My Shop' : name.trim(),
      imageBase64: imageBase64,
      address: address,
      phone: phone,
      gstin: gstin,
    );
    final db = await AppDatabase.instance;
    await db.insert('shops', shop.toMap());
    final updated = [...state.shops, shop];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveShop, shop.id);
    state = ShopProfilesState(shops: updated, activeShop: shop);
  }

  Future<void> updateShop(ShopProfile shop) async {
    final db = await AppDatabase.instance;
    final map = shop.toMap();
    await db.update('shops', map, where: 'id = ?', whereArgs: [shop.id]);
    final updated = state.shops
        .map((s) => s.id == shop.id ? shop : s)
        .toList();
    state = ShopProfilesState(shops: updated, activeShop: shop);
  }

  Future<void> deleteShop(String shopId) async {
    if (state.shops.length <= 1) return;
    final db = await AppDatabase.instance;
    await db.delete('shops', where: 'id = ?', whereArgs: [shopId]);
    final updated = state.shops.where((s) => s.id != shopId).toList();
    final active = state.activeShop.id == shopId ? updated.first : state.activeShop;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveShop, active.id);
    state = ShopProfilesState(shops: updated, activeShop: active);
  }
}

final shopProfilesProvider =
    StateNotifierProvider<ShopProfilesNotifier, ShopProfilesState>((ref) {
  return ShopProfilesNotifier();
});