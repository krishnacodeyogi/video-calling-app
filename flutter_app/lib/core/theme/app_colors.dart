import 'package:flutter/material.dart';

/// Minimalist palette: white / soft grey + one deep accent.
class AppColors {
  AppColors._();

  static const Color accent = Color(0xFF0A6E6E);       // deep teal
  static const Color accentDark = Color(0xFF075454);
  static const Color background = Color(0xFFFAFAFA);
  static const Color surface = Colors.white;
  static const Color divider = Color(0xFFEDEDED);

  static const Color textPrimary = Color(0xFF1A1A1A);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textMuted = Color(0xFF9CA3AF);

  static const Color bubbleSent = accent;
  static const Color bubbleReceived = Color(0xFFF1F1F1);

  static const Color online = Color(0xFF22C55E);
  static const Color danger = Color(0xFFDC2626);
}
