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

  // ---- Brand gradient (MuRex blue is the anchor, violet is the far stop) ----
  static const brandBlue = Color(0xFF2563EB);
  static const brandIndigo = Color(0xFF4F46E5);
  static const brandViolet = Color(0xFF6366F1);

  /// Used for primary actions, story rings and my own chat bubbles. Blue
  /// carries two thirds of the ramp so the app still reads as MuRex.
  static const brandGradient = LinearGradient(
    colors: [brandBlue, brandBlue],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const brandGradientSoft = LinearGradient(
    colors: [Color(0xFFEFF6FF), Color(0xFFF5F3FF)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const brandSweep = SweepGradient(
    colors: [brandBlue, brandBlue],
  );

  // ---- Direction C surfaces ----
  static const lightTint = Color(0xFFF7F9FF);
  static const lightTintBorder = Color(0xFFE9EDFB);
  static const lightChipTint = Color(0xFFF2F5FF);
  static const lightRoseTint = Color(0xFFFDF2F8);
  static const darkTint = Color(0xFF141826);
  static const darkTintBorder = Color(0xFF232A44);
  static const darkChipTint = Color(0xFF1B2136);
  static const darkRoseTint = Color(0xFF2A1626);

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
      secondaryContainer: isDark ? AppColors.darkChipTint : AppColors.lightChipTint,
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
      surfaceContainerHighest: isDark ? const Color(0xFF1B2136) : const Color(0xFFF1F5F9),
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
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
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
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          fontFamily: 'Cairo',
          color:
              isDark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText,
        ),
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
          animationDuration: const Duration(milliseconds: 90),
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
      // The toast is part of the app, not a black bar over it: the same
      // surface as a card, the same corner radius, a real margin, and the
      // Arabic font (without it the text fell back to a Latin-only default
      // and came out as empty boxes).
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? AppColors.darkElevatedSurface : Colors.white,
        contentTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 13,
          height: 1.5,
          color: isDark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText,
        ),
        actionTextColor: AppColors.brandBlue,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isDark ? AppColors.darkTintBorder : AppColors.lightTintBorder,
          ),
        ),
        // No shadow: the hairline edge separates it from the page, and a
        // raised toast over a list reads as a floating card, not a system
        // bubble. It also keeps the toast identical in renders and on device.
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        dismissDirection: DismissDirection.down,
      ),
    );
  }
}
