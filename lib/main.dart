import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'core/ui/snack.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The system buttons used to sit on top of the app's own bar. The app takes
  // the whole screen now, and the system bars come back with a swipe up.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // Startup must never take the app down silently: if a plugin or the
  // Supabase client throws before the first frame, the app still opens and
  // shows what went wrong instead of closing instantly. The message also
  // goes to logcat under the `flutter` tag.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('MuRex error: ${details.exceptionAsString()}');
  };

  String? startupError;
  try {
    // No-op when built without --dart-define values; the router then
    // shows the setup screen instead of crashing.
    await SupabaseService.initialize();
  } catch (error, stack) {
    startupError = error.toString();
    debugPrint('MuRex startup: Supabase initialisation failed: $error\n$stack');
  }

  final onboardingDone =
      await SecureStorage.readBool(StorageKeys.onboardingDone);
  final roleChosen = await SecureStorage.readBool('role_chosen');
  final themeRaw = await SecureStorage.read(StorageKeys.themeMode);
  final themeMode = ThemeMode.values.firstWhere(
    (mode) => mode.name == themeRaw,
    orElse: () => ThemeMode.system,
  );
  final localeRaw = await SecureStorage.read(StorageKeys.locale);
  // Arabic unless the person chose English: the app is Arabic first, and a
  // first launch should not land in a language they have to hunt a switch for.
  final initialLocale = Locale(localeRaw == 'en' ? 'en' : 'ar');

  runApp(
    ProviderScope(
      overrides: [
        routerNotifierProvider.overrideWith(
          (ref) => RouterNotifier(
              onboardingDone: onboardingDone, roleChosen: roleChosen),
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
      scaffoldMessengerKey: rootMessengerKey,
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
