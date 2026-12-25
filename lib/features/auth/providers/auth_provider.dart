import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/sync/sync_service.dart';
import '../../../services/auth_service.dart';

class AuthState {
  final bool initialized;
  final bool isAuthenticated;
  final bool offlineMode;
  final String? email;
  final String? error;

  const AuthState({
    required this.initialized,
    required this.isAuthenticated,
    required this.offlineMode,
    this.email,
    this.error,
  });

  bool get isAdmin =>
      (email ?? '').toLowerCase() == 'msah5309@gmail.com';

  factory AuthState.loading() => const AuthState(
        initialized: false,
        isAuthenticated: false,
        offlineMode: false,
      );

  AuthState copyWithError(String? error) => AuthState(
        initialized: initialized,
        isAuthenticated: isAuthenticated,
        offlineMode: offlineMode,
        email: email,
        error: error,
      );
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(AuthState.loading()) {
    _init();
  }

  Future<void> _init() async {
    try {
      final savedEmail = await AuthService.getSavedEmail();
      if (savedEmail != null && savedEmail.isNotEmpty) {
        state = AuthState(
          initialized: true,
          isAuthenticated: true,
          offlineMode: AuthService.currentUser == null,
          email: savedEmail,
        );
        if (SyncService.canSync) {
          SyncService.fullSync();
        }
      } else {
        state = const AuthState(
          initialized: true,
          isAuthenticated: false,
          offlineMode: false,
        );
      }
    } catch (_) {
      state = const AuthState(
        initialized: true,
        isAuthenticated: false,
        offlineMode: false,
      );
    }
  }

  Future<String?> signIn(String email, String password) async {
    state = state.copyWithError(null);
    final err = await AuthService.signIn(email, password);
    if (err != null) {
      state = AuthState(
        initialized: true,
        isAuthenticated: false,
        offlineMode: AuthService.currentUser == null,
        error: err,
      );
      return err;
    }

    final savedEmail = await AuthService.getSavedEmail();
    state = AuthState(
      initialized: true,
      isAuthenticated: true,
      offlineMode: AuthService.currentUser == null,
      email: savedEmail,
    );
    if (SyncService.canSync) {
      SyncService.fullSync();
    }
    return null;
  }

  Future<String?> signUp(String email, String password) async {
    state = state.copyWithError(null);
    final err = await AuthService.signUp(email, password);
    if (err != null) {
      state = AuthState(
        initialized: true,
        isAuthenticated: false,
        offlineMode: AuthService.currentUser == null,
        error: err,
      );
      return err;
    }

    final savedEmail = await AuthService.getSavedEmail();
    state = AuthState(
      initialized: true,
      isAuthenticated: true,
      offlineMode: AuthService.currentUser == null,
      email: savedEmail,
    );
    if (SyncService.canSync) {
      SyncService.fullSync();
    }
    return null;
  }

  Future<void> signOut() async {
    await AuthService.signOut();
    state = const AuthState(
      initialized: true,
      isAuthenticated: false,
      offlineMode: false,
    );
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});