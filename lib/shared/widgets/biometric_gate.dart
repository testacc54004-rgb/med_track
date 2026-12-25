import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/providers/settings_provider.dart';
import '../../services/biometric_service.dart';

class BiometricGate extends ConsumerStatefulWidget {
  const BiometricGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<BiometricGate> createState() => _State();
}

class _State extends ConsumerState<BiometricGate> {
  bool _unlocked = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryUnlock());
  }

  Future<void> _tryUnlock() async {
    final enabled = ref.read(settingsProvider).biometricEnabled;
    if (!enabled) {
      if (mounted) setState(() => _unlocked = true);
      return;
    }
    if (_checking) return;
    setState(() => _checking = true);
    final available = await BiometricService.isAvailable();
    if (!available) {
      if (mounted) setState(() { _unlocked = true; _checking = false; });
      return;
    }
    final ok = await BiometricService.authenticate();
    if (mounted) {
      setState(() { _unlocked = ok; _checking = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(settingsProvider).biometricEnabled;
    if (!enabled || _unlocked) return widget.child;

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 64),
            const SizedBox(height: 12),
            const Text('MedTrack is locked'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _checking ? null : _tryUnlock,
              child: Text(_checking ? 'Checking...' : 'Unlock with Biometrics'),
            ),
          ],
        ),
      ),
    );
  }
}