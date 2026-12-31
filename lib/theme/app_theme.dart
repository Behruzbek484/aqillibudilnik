import 'package:flutter/material.dart';

class AppColors {
  static const bgTop = Color(0xFF0B0E1A);
  static const bgMid = Color(0xFF151932);
  static const bgBottom = Color(0xFF1F1B3A);

  static const surface = Color(0xFF1B2038);
  static const surfaceLight = Color(0xFF252B48);
  static const border = Color(0x1AFFFFFF);

  static const accent = Color(0xFFFF8A3D);
  static const accentGold = Color(0xFFFFB74D);
  static const accentSoft = Color(0x33FF8A3D);

  static const success = Color(0xFF2ECC71);
  static const danger = Color(0xFFFF5A5F);
  static const info = Color(0xFF56CCF2);

  static const textPrimary = Color(0xFFF8F9FC);
  static const textSecondary = Color(0xFF9AA3B8);
}

const appBackground = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.bgTop, AppColors.bgMid, AppColors.bgBottom],
  ),
);

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorSchemeSeed: AppColors.accent,
    scaffoldBackgroundColor: AppColors.bgTop,
  );
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: AppColors.accent,
      secondary: AppColors.accentGold,
      surface: AppColors.surface,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.bgTop.withValues(alpha: 0.95),
      indicatorColor: AppColors.accentSoft,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? AppColors.accentGold : AppColors.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? AppColors.accentGold : AppColors.textSecondary,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceLight,
      contentTextStyle: const TextStyle(color: AppColors.textPrimary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

String twoDigits(int n) => n.toString().padLeft(2, '0');

String formatHm(DateTime d) => '${twoDigits(d.hour)}:${twoDigits(d.minute)}';
