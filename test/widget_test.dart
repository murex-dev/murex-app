import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:murex_app/core/routing/app_router.dart';
import 'package:murex_app/main.dart';
import 'package:murex_app/shared/providers/locale_provider.dart';
import 'package:murex_app/shared/providers/theme_mode_provider.dart';

/// Boots the app the same way main() does, but without touching secure
/// storage (its reads are error-tolerant) or Supabase.
///
/// NOTE: these tests run WITHOUT --dart-define Supabase values, so the
/// router redirects to the setup screen — that is the behaviour under
/// test: the app must show a setup screen, never crash.
void main() {
  testWidgets('app boots to the setup screen without Supabase config',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          routerNotifierProvider.overrideWith(
            (ref) => RouterNotifier(onboardingDone: false),
          ),
          themeModeProvider.overrideWith(
            (ref) => ThemeModeNotifier(initial: ThemeMode.system),
          ),
          localeProvider.overrideWith(
            (ref) => LocaleNotifier(initial: const Locale('en')),
          ),
        ],
        child: const MuRexApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Setup screen (English): "Setup needed" + "Try Again".
    expect(find.text('Setup needed'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
    // The setup screen has no app-bar wordmark and no feed.
    expect(find.text('MuRex'), findsNothing);
  });
}
