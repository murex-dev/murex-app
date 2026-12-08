import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/routing/app_router.dart';
import 'core/services/secure_storage.dart';
import 'core/services/supabase_client.dart';
import 'core/theme/app_theme.dart';
import 'shared/providers/theme_mode_provider.dart';
import 'core/localization/app_localizations.dart';
import 'shared/providers/locale_provider.dart';

/// Steps reached during startup. Every step is printed to logcat under the
/// `flutter` tag, so a launch that stops halfway can be diagnosed from the
/// device (`adb logcat -s flutter`) without attaching a debugger.
final List<String> startupTrace = <String>[];

void _trace(String step) {
  startupTrace.add(step);
  debugPrint('MuRex startup: $step');
}

void main() {
  // Everything below runs inside a guarded zone: an error thrown asynchronously
  // must never leave the app sitting on a blank screen with no explanation.
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      _trace('main() entered');

      // A widget that throws while building normally renders as an empty grey
      // box in release builds, which on a phone looks exactly like a frozen
      // white screen. Replace it with something readable.
      ErrorWidget.builder = (FlutterErrorDetails details) =>
          _BuildErrorScreen(details: details);

      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        debugPrint('MuRex error: ${details.exceptionAsString()}');
      };

      String? startupError;

      try {
        await SupabaseService.initialize().timeout(const Duration(seconds: 10));
        _trace(SupabaseService.isInitialized
            ? 'supabase: ready'
            : 'supabase: not configured');
      } catch (error, stack) {
        startupError = error.toString();
        _trace('supabase: failed ($error)');
        debugPrint(
            'MuRex startup: Supabase initialisation failed: $error\n$stack');
      }

      // Each of these reads can throw or hang on a device with a broken
      // keystore (encrypted shared preferences on some ColorOS builds never
      // answer). None of them may stop the first frame: each one has a
      // timeout and a safe default.
      var onboardingDone = false;
      try {
        onboardingDone = await SecureStorage.readBool(
          StorageKeys.onboardingDone,
        ).timeout(const Duration(seconds: 5));
        _trace('storage: onboarding flag read');
      } catch (error) {
        _trace('storage: onboarding flag unavailable ($error)');
      }

      var themeMode = ThemeMode.system;
      try {
        final themeRaw = await SecureStorage.read(StorageKeys.themeMode)
            .timeout(const Duration(seconds: 5));
        themeMode = ThemeMode.values.firstWhere(
          (mode) => mode.name == themeRaw,
          orElse: () => ThemeMode.system,
        );
        _trace('storage: theme read');
      } catch (error) {
        _trace('storage: theme unavailable ($error)');
      }

      var initialLocale = const Locale('en');
      try {
        final localeRaw = await SecureStorage.read(StorageKeys.locale)
            .timeout(const Duration(seconds: 5));
        initialLocale = Locale(localeRaw == 'ar' ? 'ar' : 'en');
        _trace('storage: locale read');
      } catch (error) {
        _trace('storage: locale unavailable ($error)');
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _trace('first frame drawn');
      });

      _trace('runApp');
      runApp(
        ProviderScope(
          overrides: [
            routerNotifierProvider.overrideWith(
              (ref) => RouterNotifier(onboardingDone: onboardingDone),
            ),
            themeModeProvider.overrideWith(
              (ref) => ThemeModeNotifier(initial: themeMode),
            ),
            localeProvider.overrideWith(
              (ref) => LocaleNotifier(initial: initialLocale),
            ),
          ],
          child: MuRexApp(startupError: startupError),
        ),
      );
    },
    (error, stack) {
      debugPrint('MuRex uncaught async error: $error\n$stack');
    },
  );
}

/// Shown in place of any widget that throws while building, in every build
/// mode, so the phone displays the reason instead of a blank screen.
class _BuildErrorScreen extends StatelessWidget {
  const _BuildErrorScreen({required this.details});

  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: const Color(0xFF7F1D1D),
        padding: const EdgeInsets.all(16),
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          child: DefaultTextStyle(
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              height: 1.4,
            ),
            child: Text('MuRex build error\n\n${details.exceptionAsString()}'),
          ),
        ),
      ),
    );
  }
}

class MuRexApp extends ConsumerWidget {
  const MuRexApp({super.key, this.startupError});

  /// Non-null when something failed during startup. Shown as a banner so a
  /// crash turns into a readable message on the device.
  final String? startupError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final isArabic = locale.languageCode == 'ar';

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      builder: (context, child) {
        final error = startupError;
        if (error == null) return child ?? const SizedBox.shrink();
        return Column(
          children: [
            Material(
              color: Colors.red.shade800,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Startup error: $error',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            ),
            Expanded(child: child ?? const SizedBox.shrink()),
          ],
        );
      },
      theme: AppTheme.themeFor(
        brightness: Brightness.light,
        isArabic: isArabic,
      ),
      darkTheme: AppTheme.themeFor(
        brightness: Brightness.dark,
        isArabic: isArabic,
      ),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
