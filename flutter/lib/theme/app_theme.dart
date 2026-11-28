import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/local_storage_service.dart';

enum AppThemeMode {
  dark('Midnight Dark', 'Classic deep dark with sleek neon glow', '🌙'),
  light('Clean White', 'Pure modern light theme with crisp contrast', '☀️');

  final String title;
  final String subtitle;
  final String iconEmoji;

  const AppThemeMode(this.title, this.subtitle, this.iconEmoji);

  static AppThemeMode fromString(String val) {
    switch (val.toUpperCase()) {
      case 'LIGHT':
      case 'WHITE':
        return AppThemeMode.light;
      case 'DARK':
      default:
        return AppThemeMode.dark;
    }
  }
}

class AppThemeNotifier extends StateNotifier<AppThemeMode> {
  AppThemeNotifier()
      : super(AppThemeMode.fromString(
            LocalStorageService.instance.getAppTheme()));

  void setTheme(AppThemeMode mode) {
    state = mode;
    LocalStorageService.instance.setAppTheme(mode.name.toUpperCase());
  }
}

final appThemeModeProvider =
    StateNotifierProvider<AppThemeNotifier, AppThemeMode>((ref) {
  return AppThemeNotifier();
});

class AppTheme {
  AppTheme._();

  // ── Exact User Specified Color Palette ──────────────────────────────
  static const Color primaryPurple = Color(0xFF7A3BFF);       // #7A3BFF
  static const Color secondaryNeonPink = Color(0xFFFF4ED8);   // #FF4ED8
  static const Color accentOrange = Color(0xFFFF9A3D);        // #FF9A3D
  static const Color mainBackground = Color(0xFF0B0F1E);      // #0B0F1E
  static const Color secondaryBackground = Color(0xFF101426); // #101426
  static const Color cardBackground = Color(0xFF14182C);      // #14182C
  static const Color elevatedCard = Color(0xFF1A1F3A);        // #1A1F3A
  static const Color searchBar = Color(0xFF1C2038);           // #1C2038
  static const Color primaryText = Color(0xFFFFFFFF);         // #FFFFFF
  static const Color secondaryText = Color(0xFF8F97B2);       // #8F97B2
  static const Color mutedText = Color(0xFF616A85);           // #616A85
  static const Color borderAndDivider = Color(0xFF252A42);    // #252A42
  static const Color successGreen = Color(0xFF00E676);        // #00E676
  static const Color informationCyan = Color(0xFF00D1FF);     // #00D1FF
  static const Color errorRed = Color(0xFFFF3D6E);            // #FF3D6E
  static const Color premiumGold = Color(0xFFFFD24D);         // #FFD24D

  // Aliases & Core Tokens for backward compatibility
  static const Color deepNight = mainBackground;
  static const Color indigoWave = cardBackground;
  static const Color neonViolet = primaryPurple;
  static const Color moonlightBlue = secondaryText;
  static const Color sunsetPink = secondaryNeonPink;

  static const Color background = mainBackground;
  static const Color surface = cardBackground;
  static const Color surfaceVariant = elevatedCard;
  static const Color card = cardBackground;

  static const Color primary = primaryPurple;
  static const Color primaryLight = secondaryNeonPink;
  static const Color secondary = secondaryNeonPink;
  static const Color tertiary = accentOrange;
  static const Color accent = accentOrange;

  static const Color onBackground = primaryText;
  static const Color onSurface = primaryText;
  static const Color onSurfaceVariant = secondaryText;
  static const Color onPrimary = primaryText;

  static const Color shimmerBase = cardBackground;
  static const Color shimmerHighlight = elevatedCard;
  static const Color divider = borderAndDivider;

  // ── Exact User Specified Gradient Colors ─────────────────────────────
  // Primary Gradient: linear-gradient(135deg, #7A3BFF, #FF4ED8)
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryPurple, secondaryNeonPink],
  );

  // Play Button Gradient: linear-gradient(135deg, #FF9A3D, #FF4ED8, #7A3BFF)
  static const LinearGradient playButtonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentOrange, secondaryNeonPink, primaryPurple],
  );

  // Premium Gradient: linear-gradient(135deg, #FF9A3D, #FFD24D)
  static const LinearGradient premiumGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentOrange, premiumGold],
  );

  // Background Gradient: linear-gradient(180deg, #101426, #0B0F1E)
  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [secondaryBackground, mainBackground],
  );

  // Card Gradient: linear-gradient(135deg, #1A1F3A, #2A1F46)
  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [elevatedCard, Color(0xFF2A1F46)],
  );

  // Mini player gradient
  static const LinearGradient miniPlayerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [cardBackground, elevatedCard],
  );

  // Bottom nav gradient
  static const LinearGradient bottomNavGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.transparent, mainBackground],
  );

  // Dynamic Theme Helpers
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color getBackground(BuildContext context) =>
      isDark(context) ? mainBackground : const Color(0xFFF8FAFC);

  static Color getSecondaryBackground(BuildContext context) =>
      isDark(context) ? secondaryBackground : const Color(0xFFF1F5F9);

  static Color getSurface(BuildContext context) =>
      isDark(context) ? cardBackground : Colors.white;

  static Color getSurfaceVariant(BuildContext context) =>
      isDark(context) ? elevatedCard : const Color(0xFFF1F5F9);

  static Color getCard(BuildContext context) =>
      isDark(context) ? cardBackground : Colors.white;

  static Color getTextPrimary(BuildContext context) =>
      isDark(context) ? primaryText : const Color(0xFF0F172A);

  static Color getTextSecondary(BuildContext context) =>
      isDark(context) ? secondaryText : const Color(0xFF64748B);

  static Color getTextMuted(BuildContext context) =>
      isDark(context) ? mutedText : const Color(0xFF94A3B8);

  static Color getDivider(BuildContext context) =>
      isDark(context) ? borderAndDivider : const Color(0xFFE2E8F0);

  static Color getBorder(BuildContext context) =>
      isDark(context) ? borderAndDivider : const Color(0xFFE2E8F0);

  static Color getSearchBar(BuildContext context) =>
      isDark(context) ? searchBar : const Color(0xFFF1F5F9);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: mainBackground,
      primaryColor: primaryPurple,
      dialogTheme: const DialogThemeData(backgroundColor: cardBackground),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: cardBackground),
      colorScheme: const ColorScheme.dark(
        surface: cardBackground,
        surfaceContainerHighest: elevatedCard,
        primary: primaryPurple,
        secondary: secondaryNeonPink,
        tertiary: accentOrange,
        error: errorRed,
        outline: borderAndDivider,
        onSurface: primaryText,
        onPrimary: primaryText,
      ),
      textTheme: TextTheme(
        displayLarge: const TextStyle(color: primaryText, fontWeight: FontWeight.w700),
        displayMedium: const TextStyle(color: primaryText, fontWeight: FontWeight.w700),
        displaySmall: const TextStyle(color: primaryText, fontWeight: FontWeight.w600),
        headlineLarge: const TextStyle(color: primaryText, fontWeight: FontWeight.w700),
        headlineMedium: const TextStyle(color: primaryText, fontWeight: FontWeight.w600),
        headlineSmall: const TextStyle(color: primaryText, fontWeight: FontWeight.w600),
        titleLarge: const TextStyle(color: primaryText, fontWeight: FontWeight.w600),
        titleMedium: const TextStyle(color: primaryText, fontWeight: FontWeight.w500),
        titleSmall: const TextStyle(color: secondaryText, fontWeight: FontWeight.w500),
        bodyLarge: const TextStyle(color: primaryText),
        bodyMedium: const TextStyle(color: primaryText),
        bodySmall: const TextStyle(color: secondaryText),
        labelLarge: const TextStyle(color: primaryText, fontWeight: FontWeight.w600),
        labelMedium: const TextStyle(color: secondaryText),
        labelSmall: const TextStyle(color: mutedText),
      ).apply(
        fontFamilyFallback: const [
          'Noto Color Emoji',
          'NotoColorEmoji',
          'Apple Color Emoji',
          'Segoe UI Emoji',
        ],
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: primaryText,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          fontFamilyFallback: [
            'Noto Color Emoji',
            'NotoColorEmoji',
            'Apple Color Emoji',
            'Segoe UI Emoji',
          ],
        ),
        iconTheme: IconThemeData(color: secondaryText),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: secondaryBackground,
        selectedItemColor: secondaryNeonPink,
        unselectedItemColor: secondaryText,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: cardBackground,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(
            color: borderAndDivider,
            width: 1,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(color: borderAndDivider, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: searchBar,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderAndDivider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderAndDivider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryPurple, width: 1.5),
        ),
        hintStyle: const TextStyle(color: mutedText),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryPurple,
          foregroundColor: primaryText,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      iconTheme: const IconThemeData(color: secondaryText),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
    );
  }

  static ThemeData get lightTheme {
    const lightBackground = Color(0xFFF8FAFC);
    const lightSurface = Color(0xFFFFFFFF);
    const lightSurfaceVariant = Color(0xFFF1F5F9);
    const lightOnBackground = Color(0xFF0F172A);
    const lightOnSurface = Color(0xFF1E293B);
    const lightOnSurfaceVariant = Color(0xFF64748B);
    const lightDivider = Color(0xFFE2E8F0);

    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBackground,
      primaryColor: primary,
      dialogTheme: const DialogThemeData(backgroundColor: lightSurface),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: lightSurface),
      colorScheme: const ColorScheme.light(
        surface: lightSurface,
        surfaceContainerHighest: lightSurfaceVariant,
        primary: primary,
        secondary: secondary,
        tertiary: tertiary,
        onSurface: lightOnSurface,
        onPrimary: onPrimary,
      ),
      textTheme: TextTheme(
        displayLarge: const TextStyle(color: lightOnBackground, fontWeight: FontWeight.w700),
        displayMedium: const TextStyle(color: lightOnBackground, fontWeight: FontWeight.w700),
        displaySmall: const TextStyle(color: lightOnBackground, fontWeight: FontWeight.w600),
        headlineLarge: const TextStyle(color: lightOnBackground, fontWeight: FontWeight.w700),
        headlineMedium: const TextStyle(color: lightOnBackground, fontWeight: FontWeight.w600),
        headlineSmall: const TextStyle(color: lightOnBackground, fontWeight: FontWeight.w600),
        titleLarge: const TextStyle(color: lightOnBackground, fontWeight: FontWeight.w600),
        titleMedium: const TextStyle(color: lightOnSurface, fontWeight: FontWeight.w500),
        titleSmall: const TextStyle(color: lightOnSurfaceVariant, fontWeight: FontWeight.w500),
        bodyLarge: const TextStyle(color: lightOnSurface),
        bodyMedium: const TextStyle(color: lightOnSurface),
        bodySmall: const TextStyle(color: lightOnSurfaceVariant),
        labelLarge: const TextStyle(color: lightOnBackground, fontWeight: FontWeight.w600),
        labelMedium: const TextStyle(color: lightOnSurface),
        labelSmall: const TextStyle(color: lightOnSurfaceVariant),
      ).apply(
        fontFamilyFallback: const [
          'Noto Color Emoji',
          'NotoColorEmoji',
          'Apple Color Emoji',
          'Segoe UI Emoji',
        ],
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: lightOnBackground,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          fontFamilyFallback: [
            'Noto Color Emoji',
            'NotoColorEmoji',
            'Apple Color Emoji',
            'Segoe UI Emoji',
          ],
        ),
        iconTheme: IconThemeData(color: lightOnBackground),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        selectedItemColor: primary,
        unselectedItemColor: lightOnSurfaceVariant,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: lightDivider, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(color: lightDivider, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: lightDivider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: lightDivider),
        ),
        hintStyle: const TextStyle(color: lightOnSurfaceVariant),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),
      iconTheme: const IconThemeData(color: lightOnBackground),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
    );
  }

  static ThemeData getTheme(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.light:
        return lightTheme;
      case AppThemeMode.dark:
        return darkTheme;
    }
  }
}
