import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'data/sync/sync_service.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/settings/providers/settings_provider.dart';
import 'shared/widgets/biometric_gate.dart';
import 'shared/widgets/sync_banner.dart';

class MedTrackApp extends ConsumerStatefulWidget {
  const MedTrackApp({super.key});

  @override
  ConsumerState<MedTrackApp> createState() => _MedTrackAppState();
}

class _MedTrackAppState extends ConsumerState<MedTrackApp> {
  @override
  void initState() {
    super.initState();
    SyncConnectivityNotifier.bind((offline) {
      if (!mounted) return;
      ref.read(offlineProvider.notifier).state = offline;
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsProvider);
    // Ensure auth provider initializes on app start (offline instant if no keys)
    ref.watch(authProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: settings.themeMode,
      routerConfig: router,
      builder: (context, child) {
        return BiometricGate(
          child: SyncBanner(
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}