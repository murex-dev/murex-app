import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:murex_app/core/localization/app_ar.dart';
import 'package:murex_app/core/localization/app_en.dart';
import 'package:murex_app/core/localization/app_localizations.dart';
import 'package:murex_app/features/plans/plans_screen.dart';

/// The guard that runs before every build.
///
/// Two defects reached a release because nothing checked for them: a constant
/// name (`plansNoPayment`) printed on a screen where a sentence belonged, and
/// a zero typed in the Arabic-Indic range sitting next to a Latin one, which
/// reads as a stray dot. Both are mechanical, so a machine catches them:
///
///  1. every user-visible literal in `lib/` must be a sentence, not an
///     identifier;
///  2. one numeral style for the whole app (Latin digits), never a mix;
///  3. every `l10n.t('…')` key must exist in both languages;
///  4. the rendered plans screen must survive all three, and its button must
///     do something when pressed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final arabicDigits = RegExp('[\u0660-\u0669]');
  // a constant name, not a sentence: camelCase with a hump, or snake_case
  final identifier = RegExp(
      r'^(?:[a-z][a-zA-Z0-9]*(?:_[a-z0-9]+)+|[a-z]+(?:[A-Z][a-z0-9]*)+)$');

  /// Words that are Latin by nature and stay Latin on screen.
  const allowed = {
    'iOS',
    'macOS',
    'GitHub',
    'LinkedIn',
    'YouTube',
    'MuRex',
    'Flutter',
    'Supabase',
    'WhatsApp',
  };

  /// Every user-visible literal in the app, with where it came from.
  Iterable<(String, String, int)> uiLiterals() sync* {
    final textCall = RegExp(r'''Text\(\s*(?:const\s*)?'([^'\\\n]*)'\s*[,)]''');
    final namedArg = RegExp(
        r'''(?:labelText|hintText|helperText|tooltip|subtitle|title|message):\s*'([^'\\\n]*)'\s*[,)]''');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final match in textCall.allMatches(lines[i])) {
          yield (entity.path, match.group(1)!.trim(), i + 1);
        }
        for (final match in namedArg.allMatches(lines[i])) {
          yield (entity.path, match.group(1)!.trim(), i + 1);
        }
      }
    }
  }

  test('no constant name is printed where a sentence belongs', () {
    final offenders = <String>[];
    for (final (path, text, line) in uiLiterals()) {
      if (text.isEmpty) continue;
      if (allowed.contains(text)) continue;
      final token = text.split(RegExp(r'[\s:·,.]')).first;
      if (identifier.hasMatch(token) && !allowed.contains(token)) {
        offenders.add('$path:$line  "$text"');
      }
    }
    expect(offenders, isEmpty,
        reason: 'A screen would print an identifier instead of a sentence:\n'
            '${offenders.join('\n')}');
  });

  test('one numeral style: no Arabic-Indic digits in user-visible text', () {
    final offenders = <String>[];
    for (final (path, text, line) in uiLiterals()) {
      if (arabicDigits.hasMatch(text)) {
        offenders.add('$path:$line  "$text"');
      }
    }
    expect(offenders, isEmpty,
        reason: 'Mixed numerals read as broken glyphs (the Arabic-Indic zero '
            'is a bare dot). Use Latin digits:\n${offenders.join('\n')}');
  });

  test('every translation key exists in both languages', () {
    final missingInAr = enStrings.keys.where((k) => !arStrings.containsKey(k));
    final missingInEn = arStrings.keys.where((k) => !enStrings.containsKey(k));
    expect(missingInAr, isEmpty, reason: 'Arabic is missing these keys');
    expect(missingInEn, isEmpty, reason: 'English is missing these keys');

    final callSite = RegExp(r'''\.t\(\s*'([^']+)'\s*\)''');
    final unknown = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final match in callSite.allMatches(source)) {
        final key = match.group(1)!;
        if (!AppLocalizations.allKeys.contains(key)) {
          unknown.add('${entity.path}: $key');
        }
      }
    }
    expect(unknown, isEmpty,
        reason: 'These t() keys are in neither map, so the key itself would '
            'reach the screen:\n${unknown.join('\n')}');
  });

  testWidgets('the plans screen renders sentences, not keys or glyphs',
      (tester) async {
    // the plans screen is a long page: give it a phone-shaped viewport so the
    // button it taps is really on screen
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
      locale: Locale('ar'),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: PlansScreen()),
    )));
    await tester.pumpAndSettle();

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .where((t) => t.isNotEmpty)
        .toList();
    expect(texts, isNotEmpty);

    for (final text in texts) {
      expect(arabicDigits.hasMatch(text), isFalse,
          reason: 'Arabic-Indic digit in a rendered screen: "$text"');
      final token = text.split(RegExp(r'[\s:·,.]')).first;
      expect(identifier.hasMatch(token), isFalse,
          reason: 'An identifier reached the screen: "$text"');
    }

    // the request must not dead-end: pressing it changes the screen
    final button = find.text('اطلب برو بلس');
    await tester.scrollUntilVisible(button, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('طلب مرفوع'), findsWidgets);
    expect(find.text('اطلب برو بلس'), findsNothing);
    expect(find.text('طلبك مرفوع ومستني المراجعة'), findsOneWidget);
  });
}
