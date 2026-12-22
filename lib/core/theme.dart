import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();

  static const Color bgDark = Color(0xFF06111E);
  static const Color surfaceDark = Color(0xFF0B1D31);
  static const Color surfaceElevatedDark = Color(0xFF10273F);
  static const Color bgLight = Color(0xFFF3F7FB);
  static const Color surfaceLight = Color(0xFFFFFFFF);

  static const Color mint = Color(0xFF00E5A8);
  static const Color cyan = Color(0xFF2DD4FF);
  static const Color coral = Color(0xFFFF5C7C);
  static const Color amber = Color(0xFFFFB84D);
  static const Color textPrimaryDark = Color(0xFFF2F7FB);
  static const Color textMutedDark = Color(0xFF8DA4BC);
  static const Color textPrimaryLight = Color(0xFF0C1B2C);
  static const Color textMutedLight = Color(0xFF4E647A);
}

class AppTheme {
  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: AppColors.mint,
      onPrimary: Color(0xFF041B14),
      secondary: AppColors.cyan,
      onSecondary: Color(0xFF03202B),
      surface: AppColors.surfaceDark,
      onSurface: AppColors.textPrimaryDark,
      error: AppColors.coral,
    );
    return _build(
      scheme: scheme,
      scaffoldBg: AppColors.bgDark,
      cardBg: AppColors.surfaceDark,
      elevatedBg: AppColors.surfaceElevatedDark,
      muted: AppColors.textMutedDark,
      border: const Color(0xFF1A3552),
    );
  }

  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: Color(0xFF00A67E),
      onPrimary: Colors.white,
      secondary: Color(0xFF00A5CC),
      onSecondary: Colors.white,
      surface: AppColors.surfaceLight,
      onSurface: AppColors.textPrimaryLight,
      error: Color(0xFFE04568),
    );
    return _build(
      scheme: scheme,
      scaffoldBg: AppColors.bgLight,
      cardBg: AppColors.surfaceLight,
      elevatedBg: const Color(0xFFEAF2F9),
      muted: AppColors.textMutedLight,
      border: const Color(0xFFD7E3EF),
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required Color scaffoldBg,
    required Color cardBg,
    required Color elevatedBg,
    required Color muted,
    required Color border,
  }) {
    final baseText = ThemeData(fontFamily: 'NotoSansKhmer').textTheme;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      fontFamily: 'NotoSansKhmer',
      brightness: scheme.brightness,
      textTheme: baseText.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
        fontFamily: 'NotoSansKhmer',
      ),
      cardColor: cardBg,
      dividerColor: border,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevatedBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.mint, width: 1.6),
        ),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        labelStyle: TextStyle(color: muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(
            fontFamily: 'NotoSansKhmer',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(
            fontFamily: 'NotoSansKhmer',
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontFamily: 'NotoSansKhmer',
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: scheme.onSurface,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            color: states.contains(WidgetState.selected) ? scheme.primary : muted,
            size: 23,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cardBg,
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: muted),
        selectedLabelTextStyle: TextStyle(color: scheme.primary, fontFamily: 'NotoSansKhmer', fontWeight: FontWeight.w600),
        unselectedLabelTextStyle: TextStyle(color: muted, fontFamily: 'NotoSansKhmer'),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
