import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class VoiceService {
  VoiceService._();

  static final stt.SpeechToText _speech = stt.SpeechToText();
  static bool _ready = false;

  static bool get isListening => _speech.isListening;

  static Future<bool> _ensure() async {
    if (_ready) return true;
    try {
      _ready = await _speech.initialize();
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  static Future<String?> listenOnce({
    Duration timeout = const Duration(seconds: 12),
    String? localeId,
  }) async {
    if (!kIsWeb) {
      try {
        final status = await Permission.microphone.request();
        if (!status.isGranted) return null;
      } catch (_) {}
    }

    if (!await _ensure()) return null;

    final completer = Completer<String?>();
    Timer? timer;

    try {
      await _speech.listen(
        onResult: (r) {
          if (r.finalResult) {
            if (!completer.isCompleted) {
              completer.complete(r.recognizedWords.trim());
            }
          }
        },
        listenFor: timeout,
        pauseFor: const Duration(seconds: 2),
        localeId: localeId ?? 'en_IN',
      );

      timer = Timer(timeout + const Duration(seconds: 1), () {
        if (!completer.isCompleted) completer.complete(null);
      });

      final res = await completer.future;
      timer.cancel();
      try {
        await _speech.stop();
      } catch (_) {}
      if (res == null || res.isEmpty) return null;
      return res;
    } catch (_) {
      timer?.cancel();
      try {
        await _speech.stop();
      } catch (_) {}
      return null;
    }
  }
}