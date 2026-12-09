import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:murex_app/core/localization/app_localizations.dart';
import 'package:murex_app/core/theme/app_theme.dart';
import 'package:murex_app/core/ui/snack.dart';
import 'package:murex_app/features/projects/new_project_screen.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Docs extends PathProviderPlatform {
  _Docs(this.root);
  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

class _Picker extends ImagePickerPlatform {
  _Picker(this.path);
  final String path;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async =>
      XFile(path);
}

late Directory root;
late Directory docs;
late Directory cache;
late File picked;
final pngBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

void main() {
  setUpAll(() async {
    // real IO happens outside the fake clock: a testWidgets body cannot await
    // the file system
    root = await Directory.systemTemp.createTemp('murex_pick_');
    docs = Directory('${root.path}/docs')..createSync();
    cache = Directory('${root.path}/cache')..createSync();
    picked = File('${cache.path}/photo.png')..writeAsBytesSync(pngBytes);
    await (FontLoader('Cairo')
          ..addFont(Future.value(ByteData.sublistView(
              File('/tmp/murex-work/assets/fonts/Cairo-Regular.ttf')
                  .readAsBytesSync()))))
        .load();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(File(
                  '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
              .readAsBytesSync()))))
        .load();
  });

  testWidgets('a picked image is saved where the app owns it',
      (tester) async {
    PathProviderPlatform.instance = _Docs(docs.path);
    ImagePickerPlatform.instance = _Picker(picked.path);
    SharedPreferences.setMockInitialValues({});

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/',
      observers: [SnackClearObserver()],
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Center(
              child: FilledButton(
                key: const Key('harness-open'),
                onPressed: () => context.push('/projects/new'),
                child: const Text('HARNESS OPEN'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/projects/new',
          builder: (context, state) => const NewProjectScreen(),
        ),
      ],
    );

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        scaffoldMessengerKey: rootMessengerKey,
        locale: const Locale('ar'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ar'), Locale('en')],
        theme: AppTheme.themeFor(brightness: Brightness.light, isArabic: true),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('harness-open')));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    await tester.enterText(find.byType(TextField).first, 'متجر ملابس');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('اختار صورة'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    // the save copies a file and writes prefs: real IO under fake time, so
    // give it room instead of waiting for the screen to settle
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    late List<String> rows;
    await tester.runAsync(() async {
      final prefs = await SharedPreferences.getInstance();
      rows = prefs.getStringList('pilot.projects') ?? const <String>[];
    });
    expect(rows, isNotEmpty);

    final row = rows.first;
    expect(row.contains('image_name'), isTrue);
    final name = RegExp(r'"image_name":"([^"]+)"').firstMatch(row)!.group(1)!;
    expect(name.endsWith('.png'), isTrue);

    // the row points at the app's own folder, and the file is really there
    final stored = File('${docs.path}/projects/$name');
    expect(stored.existsSync(), isTrue);
    expect(stored.readAsBytesSync(), pngBytes);
    expect(row.contains(stored.path), isTrue);

    // the cache can go: the project keeps its picture
    cache.deleteSync(recursive: true);
    expect(stored.existsSync(), isTrue);
  });
}
