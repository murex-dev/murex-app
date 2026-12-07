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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // No-op when built without --dart-define values; the router then
  // shows the setup screen instead of crashing.
  await SupabaseService.initialize();

  final onboardingDone =
      await SecureStorage.readBool(StorageKeys.onboardingDone);
  final themeRaw = await SecureStorage.read(StorageKeys.themeMode);
  final themeMode = ThemeMode.values.firstWhere(
    (mode) => mode.name == themeRaw,
    orElse: () => ThemeMode.system,
  );
  final localeRaw = await SecureStorage.read(StorageKeys.locale);
  final initialLocale = Locale(localeRaw == 'ar' ? 'ar' : 'en');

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
      child: const MuRexApp(),
    ),
  );
}

class MuRexApp extends ConsumerWidget {
  const MuRexApp({super.key});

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
