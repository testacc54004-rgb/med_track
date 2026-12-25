import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';
import '../data/sync/sync_service.dart';

class AuthService {
  AuthService._();

  static const _kLocalUsers = 'local_users_map';
  static const _kSessionEmail = 'session_email';
  static const _kSessionAdmin = 'session_is_admin';

  static bool get isSupabaseAvailable =>
      AppConfig.hasSupabaseCredentials && SupabaseBootstrap.initialized;

  static User? get currentUser =>
      isSupabaseAvailable ? Supabase.instance.client.auth.currentUser : null;

  static bool isAdminEmail(String email) =>
      email.trim().toLowerCase() == AppConfig.adminEmail.toLowerCase();

  static bool isAdminPassword(String password) =>
      password == AppConfig.adminPassword;

  /// Returns currently signed-in email from Supabase OR saved local session.
  static Future<String?> getSavedEmail() async {
    try {
      final supaEmail = currentUser?.email;
      if (supaEmail != null && supaEmail.isNotEmpty) return supaEmail;
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_kSessionEmail);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> hasSession() async {
    final email = await getSavedEmail();
    return email != null && email.isNotEmpty;
  }

  static Future<void> _saveLocalSession(String email, {required bool isAdmin}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSessionEmail, email.trim().toLowerCase());
    await prefs.setBool(_kSessionAdmin, isAdmin);
  }

  static Future<void> _clearLocalSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSessionEmail);
    await prefs.remove(_kSessionAdmin);
  }

  static Future<Map<String, String>> _loadLocalUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kLocalUsers);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> _saveLocalUser(String email, String password) async {
    final users = await _loadLocalUsers();
    users[email.trim().toLowerCase()] = password;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocalUsers, jsonEncode(users));
  }

  static Future<String?> signIn(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanPass = password;

    if (cleanEmail.isEmpty || cleanPass.isEmpty) {
      return 'Enter email and password';
    }

    // 1. Super Admin login (works offline too)
    if (isAdminEmail(cleanEmail)) {
      if (!isAdminPassword(cleanPass)) {
        return 'Wrong admin password';
      }

      if (isSupabaseAvailable) {
        try {
          await Supabase.instance.client.auth.signInWithPassword(
            email: cleanEmail,
            password: cleanPass,
          );
        } catch (_) {
          // Try auto-creating the admin user in Supabase if not present yet
          try {
            await Supabase.instance.client.auth.signUp(
              email: cleanEmail,
              password: cleanPass,
            );
            await Supabase.instance.client.auth.signInWithPassword(
              email: cleanEmail,
              password: cleanPass,
            );
          } catch (_) {
            // Still allow local admin login if Supabase rejects/offline
          }
        }
      }

      await _saveLocalUser(cleanEmail, cleanPass);
      await _saveLocalSession(cleanEmail, isAdmin: true);
      return null;
    }

    // 2. Normal user: try Supabase if available
    if (isSupabaseAvailable) {
      try {
        await Supabase.instance.client.auth.signInWithPassword(
          email: cleanEmail,
          password: cleanPass,
        );
        await _saveLocalSession(cleanEmail, isAdmin: false);
        return null;
      } catch (e) {
        // Fall back to local saved users (offline or local signup)
        final localUsers = await _loadLocalUsers();
        if (localUsers.containsKey(cleanEmail)) {
          if (localUsers[cleanEmail] == cleanPass) {
            await _saveLocalSession(cleanEmail, isAdmin: false);
            return null;
          }
          return 'Incorrect password';
        }
        return e.toString();
      }
    }

    // 3. Offline only mode
    final localUsers = await _loadLocalUsers();
    if (!localUsers.containsKey(cleanEmail)) {
      return 'No local account found. Please Sign Up first.';
    }
    if (localUsers[cleanEmail] != cleanPass) {
      return 'Incorrect password';
    }
    await _saveLocalSession(cleanEmail, isAdmin: false);
    return null;
  }

  static Future<String?> signUp(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      return 'Enter a valid email';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters';
    }

    if (isAdminEmail(cleanEmail)) {
      if (!isAdminPassword(password)) {
        return 'Admin email is reserved';
      }
      return signIn(cleanEmail, password);
    }

    await _saveLocalUser(cleanEmail, password);

    if (isSupabaseAvailable) {
      try {
        await Supabase.instance.client.auth.signUp(
          email: cleanEmail,
          password: password,
        );
        try {
          await Supabase.instance.client.auth.signInWithPassword(
            email: cleanEmail,
            password: password,
          );
        } catch (_) {
          // If email confirmation is enabled in Supabase, local session still works.
        }
      } catch (_) {
        // Offline signup succeeded locally.
      }
    }

    await _saveLocalSession(cleanEmail, isAdmin: false);
    return null;
  }

  static Future<String?> resetPassword(String email) async {
    if (!isSupabaseAvailable) {
      return 'Offline mode: password reset works only with internet';
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email.trim());
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  static Future<void> signOut() async {
    await _clearLocalSession();
    if (isSupabaseAvailable) {
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (_) {}
    }
  }
}