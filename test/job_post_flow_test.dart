import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:murex_app/core/localization/app_localizations.dart';
import 'package:murex_app/features/jobs/jobs_screen.dart';
import 'package:murex_app/features/jobs/new_job_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Posting a job has to work on a phone where the database is not ready.
///
// This test runs with Supabase uninitialised, which is the worst case: every
// write to the server fails. The posting must still complete, appear at the
// top of the list, and be on the device afterwards, because the pilot build
// cannot answer a real posting with an error about a migration.
void main() {
  testWidgets('a job posts, lands at the top of the list, with no database',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final router = GoRouter(
      initialLocation: '/jobs',
      routes: [
        GoRoute(path: '/jobs', builder: (_, __) => const JobsScreen()),
        GoRoute(path: '/jobs/new', builder: (_, __) => const NewJobScreen()),
      ],
    );

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();

    // the real path: the action on the list, not a route typed in by the test
    await tester.tap(find.widgetWithText(TextButton, 'انشر فرصة'));
    await tester.pumpAndSettle();

    // 1. submitting an empty form says what is wrong, under the field, and
    //    does not leave the screen
    await tester.tap(find.text('انشر الفرصة'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب عنوان واضح، 4 حروف على الأقل.'), findsOneWidget);
    expect(find.text('اختار التخصص المطلوب للشغل.'), findsOneWidget);
    expect(find.byType(NewJobScreen), findsOneWidget);

    // 2. fill it in and post
    await tester.enterText(find.byType(TextField).first, 'موقع لمشروعي');
    await tester.tap(find.byIcon(Icons.expand_more_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تطبيقات موبايل').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('انشر الفرصة'));
    await tester.pumpAndSettle();

    // 3. back on the list, with the posting at the top and a quiet line
    expect(find.byType(NewJobScreen), findsNothing);
    expect(find.text('موقع لمشروعي'), findsOneWidget);
    expect(find.text('فرصتك اتنشرت وظهرت فوق.'), findsOneWidget);

    // 4. and it is really on the device, not just in memory
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList('pilot.jobs') ?? const <String>[];
    expect(stored.any((row) => row.contains('موقع لمشروعي')), isTrue);
  });
}
