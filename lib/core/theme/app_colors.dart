import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF2E7D32);
  static const Color primaryDark = Color(0xFF1B5E20);
  static const Color secondary = Color(0xFF8D6E63);
  static const Color accent = Color(0xFFF9A825);

  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFF9A825);
  static const Color danger = Color(0xFFD32F2F);
  static const Color info = Color(0xFF1976D2);

  static const Color dueRecent = Color(0xFF2E7D32);
  static const Color dueMedium = Color(0xFFF9A825);
  static const Color dueOverdue = Color(0xFFD32F2F);
  static const Color advance = Color(0xFF1976D2);

  static const Color lightBg = Color(0xFFF7F9F7);
  static const Color lightSurface = Colors.white;
  static const Color darkBg = Color(0xFF121512);
  static const Color darkSurface = Color(0xFF1E221E);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF1B5E20), Color(0xFF43A047)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient blueGradient = LinearGradient(
    colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient warmGradient = LinearGradient(
    colors: [Color(0xFFF57F17), Color(0xFFFFB300)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient roseGradient = LinearGradient(
    colors: [Color(0xFFB71C1C), Color(0xFFEF5350)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}