import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  final String shopName;
  final String shopAddress;
  final String shopPhone;
  final String shopGstin;
  final int reminderHour;
  final int reminderMinute;
  final int lowStockThreshold;
  final ThemeMode themeMode;
  final bool biometricEnabled;

  const AppSettings({
    this.shopName = 'MedTrack Ayurvedic Shop',
    this.shopAddress = '',
    this.shopPhone = '',
    this.shopGstin = '',
    this.reminderHour = 10,
    this.reminderMinute = 0,
    this.lowStockThreshold = 5,
    this.themeMode = ThemeMode.system,
    this.biometricEnabled = false,
  });

  AppSettings copyWith({
    String? shopName,
    String? shopAddress,
    String? shopPhone,
    String? shopGstin,
    int? reminderHour,
    int? reminderMinute,
    int? lowStockThreshold,
    ThemeMode? themeMode,
    bool? biometricEnabled,
  }) {
    return AppSettings(
      shopName: shopName ?? this.shopName,
      shopAddress: shopAddress ?? this.shopAddress,
      shopPhone: shopPhone ?? this.shopPhone,
      shopGstin: shopGstin ?? this.shopGstin,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      themeMode: themeMode ?? this.themeMode,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
    );
  }
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier() : super(const AppSettings()) {
    _load();
  }

  static const _kShopName = 'shop_name';
  static const _kShopAddress = 'shop_address';
  static const _kShopPhone = 'shop_phone';
  static const _kShopGstin = 'shop_gstin';
  static const _kRemHour = 'reminder_hour';
  static const _kRemMinute = 'reminder_minute';
  static const _kLowStock = 'low_stock_threshold';
  static const _kThemeMode = 'theme_mode';
  static const _kBiometric = 'biometric_enabled';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeStr = prefs.getString(_kThemeMode) ?? 'system';
      final themeMode = themeStr == 'dark'
          ? ThemeMode.dark
          : themeStr == 'light'
              ? ThemeMode.light
              : ThemeMode.system;

      if (!mounted) return;
      state = state.copyWith(
        shopName: prefs.getString(_kShopName) ?? state.shopName,
        shopAddress: prefs.getString(_kShopAddress) ?? state.shopAddress,
        shopPhone: prefs.getString(_kShopPhone) ?? state.shopPhone,
        shopGstin: prefs.getString(_kShopGstin) ?? state.shopGstin,
        reminderHour: prefs.getInt(_kRemHour) ?? state.reminderHour,
        reminderMinute: prefs.getInt(_kRemMinute) ?? state.reminderMinute,
        lowStockThreshold: prefs.getInt(_kLowStock) ?? state.lowStockThreshold,
        themeMode: themeMode,
        biometricEnabled: prefs.getBool(_kBiometric) ?? state.biometricEnabled,
      );
    } catch (_) {
      // Defaults remain if prefs unavailable (e.g. tests)
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kShopName, state.shopName);
      await prefs.setString(_kShopAddress, state.shopAddress);
      await prefs.setString(_kShopPhone, state.shopPhone);
      await prefs.setString(_kShopGstin, state.shopGstin);
      await prefs.setInt(_kRemHour, state.reminderHour);
      await prefs.setInt(_kRemMinute, state.reminderMinute);
      await prefs.setInt(_kLowStock, state.lowStockThreshold);
      await prefs.setString(_kThemeMode, state.themeMode.name);
      await prefs.setBool(_kBiometric, state.biometricEnabled);
    } catch (_) {}
  }

  Future<void> updateShopProfile({
    required String name,
    required String address,
    required String phone,
    required String gstin,
  }) async {
    state = state.copyWith(
      shopName: name.trim().isEmpty ? 'MedTrack Ayurvedic Shop' : name.trim(),
      shopAddress: address.trim(),
      shopPhone: phone.trim(),
      shopGstin: gstin.trim(),
    );
    await _save();
  }

  Future<void> updateReminderTime(int hour, int minute) async {
    state = state.copyWith(reminderHour: hour, reminderMinute: minute);
    await _save();
  }

  Future<void> updateLowStockThreshold(int threshold) async {
    state = state.copyWith(lowStockThreshold: threshold < 0 ? 0 : threshold);
    await _save();
  }

  Future<void> updateThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _save();
  }

  Future<void> updateBiometricEnabled(bool enabled) async {
    state = state.copyWith(biometricEnabled: enabled);
    await _save();
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier();
});