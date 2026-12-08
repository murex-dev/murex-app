import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// MuRex visual identity — exact tokens from spec §5.
///
/// Light: white background, blue #2563EB accent used sparingly.
/// Dark: near-black background, blue #3B82F6 accent.
/// No gradients, no neon, no glow, no glassmorphism. Radius 12, buttons 10.
class AppColors {
  // ---- Light theme ----
  static const lightBackground = Color(0xFFFFFFFF);
  static const lightSecondaryBackground = Color(0xFFF8F9FA);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightPrimaryText = Color(0xFF171717);
  static const lightSecondaryText = Color(0xFF737373);
  static const lightMutedText = Color(0xFFA3A3A3);
  static const lightAccent = Color(0xFF2563EB);
  static const lightBorder = Color(0xFFE5E5E5);
  static const lightDivider = Color(0xFFF0F0F0);
  /// Incoming chat bubble: a step darker than the page so the bubble has
  /// an edge instead of melting into the background (1.23:1 on white).
  static const lightBubbleIncoming = Color(0xFFE2E8F0);
  static const lightSuccess = Color(0xFF16A34A);
  static const lightWarning = Color(0xFFD97706);
  static const lightError = Color(0xFFDC2626);

  // ---- Dark theme ----
  static const darkBackground = Color(0xFF0A0A0A);
  static const darkSecondaryBackground = Color(0xFF121212);
  static const darkSurface = Color(0xFF171717);
  static const darkElevatedSurface = Color(0xFF202020);
  static const darkPrimaryText = Color(0xFFFAFAFA);
  static const darkSecondaryText = Color(0xFFA3A3A3);
  static const darkMutedText = Color(0xFF737373);
  static const darkAccent = Color(0xFF3B82F6);
  static const darkBorder = Color(0xFF292929);
  static const darkDivider = Color(0xFF222222);
  /// Incoming chat bubble in dark mode (1.31:1 on the near-black page).
  static const darkBubbleIncoming = Color(0xFF262626);
  static const darkSuccess = Color(0xFF22C55E);
  static const darkWarning = Color(0xFFF59E0B);
  static const darkError = Color(0xFFEF4444);

  // ---- Shape ----
  static const double radius = 12.0;
  static const double buttonRadius = 10.0;
}

class AppTheme {
  /// Builds the [ThemeData] for [brightness]. Arabic UI uses Cairo,
  /// Latin UI uses Inter (both via google_fonts; bundled fonts replace
  /// them later — see README).
  static ThemeData themeFor({
    required Brightness brightness,
    required bool isArabic,
  }) {
    final isDark = brightness == Brightness.dark;

    final scheme = ColorScheme(
      brightness: brightness,
      // Brand accent: one blue, used for the primary action only.
      primary: isDark ? AppColors.darkAccent : AppColors.lightAccent,
      onPrimary: Colors.white,
      primaryContainer:
          isDark ? const Color(0xFF172554) : const Color(0xFFEFF6FF),
      onPrimaryContainer:
          isDark ? const Color(0xFFBFDBFE) : const Color(0xFF1D4ED8),
      secondary: isDark ? AppColors.darkAccent : AppColors.lightAccent,
      onSecondary: Colors.white,
      // Neutral, flat surfaces for chips, avatars and secondary tiles.
      secondaryContainer:
          isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF1F5F9),
      onSecondaryContainer:
          isDark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText,
      tertiary: isDark ? AppColors.darkAccent : AppColors.lightAccent,
      onTertiary: Colors.white,
      tertiaryContainer:
          isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF1F5F9),
      onTertiaryContainer:
          isDark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText,
      error: isDark ? AppColors.darkError : AppColors.lightError,
      onError: Colors.white,
      errorContainer:
          isDark ? const Color(0xFF3B0A0A) : const Color(0xFFFEF2F2),
      onErrorContainer:
          isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
      surface: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      onSurface:
          isDark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText,
      onSurfaceVariant:
          isDark ? AppColors.darkSecondaryText : const Color(0xFF525252),
      surfaceContainerLowest:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      surfaceContainerLow:
          isDark ? const Color(0xFF191919) : const Color(0xFFFAFAFB),
      surfaceContainer:
          isDark ? const Color(0xFF1B1B1B) : const Color(0xFFF7F8FA),
      surfaceContainerHigh:
          isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F5F7),
      surfaceContainerHighest:
          isDark ? const Color(0xFF202020) : const Color(0xFFF3F4F6),
      outline: isDark ? AppColors.darkBorder : AppColors.lightBorder,
      outlineVariant:
          isDark ? AppColors.darkDivider : AppColors.lightDivider,
      inverseSurface:
          isDark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText,
      onInverseSurface:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      inversePrimary: isDark ? AppColors.lightAccent : const Color(0xFF93C5FD),
    );

    final base = isDark ? ThemeData.dark() : ThemeData.light();
    final textTheme = isArabic
        ? GoogleFonts.cairoTextTheme(base.textTheme)
        : GoogleFonts.interTextTheme(base.textTheme);

    final borderColor =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final background =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;

    return base.copyWith(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      dividerColor: isDark ? AppColors.darkDivider : AppColors.lightDivider,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor:
            isDark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.radius),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? AppColors.darkSecondaryBackground
            : AppColors.lightSecondaryBackground,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.radius),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.radius),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.radius),
          borderSide: BorderSide(
            color: isDark ? AppColors.darkAccent : AppColors.lightAccent,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.radius),
          borderSide: BorderSide(
            color: isDark ? AppColors.darkError : AppColors.lightError,
          ),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor:
              isDark ? AppColors.darkAccent : AppColors.lightAccent,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.buttonRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor:
              isDark ? AppColors.darkAccent : AppColors.lightAccent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.buttonRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor:
              isDark ? AppColors.darkAccent : AppColors.lightAccent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.buttonRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor:
              isDark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText,
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.buttonRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: background,
        elevation: 0,
        indicatorColor: (isDark ? AppColors.darkAccent : AppColors.lightAccent)
            .withOpacity(0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected =
              states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected
                ? (isDark ? AppColors.darkAccent : AppColors.lightAccent)
                : (isDark
                    ? AppColors.darkSecondaryText
                    : AppColors.lightSecondaryText),
          );
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor:
            isDark ? AppColors.darkSurface : AppColors.lightSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppColors.radius),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor:
            isDark ? AppColors.darkElevatedSurface : AppColors.lightPrimaryText,
        contentTextStyle: TextStyle(
          color: isDark ? AppColors.darkPrimaryText : Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.buttonRadius),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
