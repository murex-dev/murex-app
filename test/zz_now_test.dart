import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:murex_app/core/localization/app_localizations.dart';
import 'package:murex_app/core/theme/app_theme.dart';
import 'package:murex_app/features/explore/explore_screen.dart';
import 'package:murex_app/features/home/home_screen.dart';
import 'package:murex_app/features/posts/create_post_screen.dart';
import 'package:murex_app/features/posts/post_details_screen.dart';
import 'package:murex_app/features/auth/signup_screen.dart';
import 'package:murex_app/features/shell/app_shell.dart';

const _me = '11111111-1111-1111-1111-111111111111';

String _b64(Map<String, dynamic> m) =>
    base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');

String _jwt() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return '${_b64({'alg': 'HS256', 'typ': 'JWT'})}.${_b64({
        'sub': _me,
        'role': 'authenticated',
        'aud': 'authenticated',
        'iat': now,
        'exp': now + 7200,
        'email': 'abdo@example.com',
      })}.sig';
}

final _user = {
  'id': _me,
  'aud': 'authenticated',
  'role': 'authenticated',
  'email': 'abdo@example.com',
  'created_at': '2026-12-01T10:00:00Z',
  'app_metadata': {'provider': 'email'},
  'user_metadata': {'display_name': 'عبد الرحمن', 'username': 'abdo'},
};

final _meProfile = {
  'id': _me,
  'display_name': 'عبد الرحمن',
  'username': 'abdo',
  'bio': 'مطوّر Flutter. ببني MuRex وبحب الستريك اليومي.',
  'country': 'مصر',
  'skills': ['Flutter', 'Dart', 'Supabase', 'UI'],
  'current_learning': 'Riverpod والاختبارات',
  'github_url': 'https://github.com/abdo',
  'portfolio_url': 'https://abdo.dev',
  'avatar_path': null,
  'cover_path': null,
  'city': 'القاهرة',
};

Map<String, dynamic> _p(
  String id,
  String name,
  String user, {
  String type = 'skill',
  String? specialty,
  String? workKind,
  int? years,
  List<String> skills = const ['Flutter', 'UI'],
  String? city,
}) =>
    {
      'id': id,
      'display_name': name,
      'username': user,
      'avatar_path': null,
      'skills': skills,
      'city': city,
      'current_learning': 'Riverpod',
      'bio': '',
      'account_type': type,
      'specialty': specialty,
      'work_kind': workKind,
      'years_experience': years,
    };

final _people = [
  _p('9f1c2a44-1b7e-4c2a-9d31-77a1c0b2e001', 'سارة عبد الله', 'sara',
      years: 4, skills: const ['Flutter', 'UI'], city: 'القاهرة'),
  _p('3b8d5e70-2c41-4f8a-8e02-55d9a1c3b102', 'يوسف حسن', 'youssef',
      specialty: 'developer',
      years: 3,
      skills: const ['Kotlin', 'Firebase'],
      city: 'القاهرة'),
  _p('c74a1f28-6d93-4b57-a1e4-02b8c5d7e203', 'نور الدين', 'nour',
      specialty: 'content',
      years: 2,
      skills: const ['Figma', 'UI'],
      city: 'الإسكندرية'),
  _p('1e6b9c02-8a37-4d61-b5c9-4f2a7e1d3304', 'كريم مصطفى', 'karim',
      type: 'business',
      workKind: 'company',
      skills: const ['Node', 'Postgres'],
      city: 'دبي'),
  _p('5a2f7d91-3e84-4c09-9b16-8d3f2a5c4405', 'مريم فؤاد', 'mariam',
      type: 'business',
      workKind: 'hiring',
      skills: const ['Flutter'],
      city: 'دبي'),
  _p('8d3e1b56-7f29-4a83-96c0-1b4e7d2f5506', 'أحمد شريف', 'ahmed',
      specialty: 'marketing',
      years: 6,
      skills: const ['SEO', 'Analytics'],
      city: 'الرياض'),
];

final _profileCards = [
  for (final p in _people) {...p, 'bio': 'مطوّر Flutter وبشتغل على مشاريع صغيرة'},
];

final _stories = [
  for (final p in _people.take(5))
    {
      'id': 'st-${p['id']}',
      'author_id': p['id'],
      'created_at': '2026-12-08T18:00:00Z',
      'profiles': p,
    },
];

final _posts = [
  {
    'id': 'post-code-1',
    'author_id': _people[1]['id'],
    'created_at': '2026-12-08T18:40:00Z',
    'body': 'جربت نمط الـ repository في المشروع وطلع أنضف بكتير، كل الوصول للداتا بقى في مكان واحد:\n'
        '```dart\n'
        'class PostRepository {\n'
        '  PostRepository(this._client);\n'
        '  final SupabaseClient _client;\n'
        '\n'
        '  Future<List<Post>> latest() async {\n'
        "    final rows = await _client.from('posts').select();\n"
        '    return rows.map(Post.fromMap).toList();\n'
        '  }\n'
        '}\n'
        '```\n'
        'الكود كامل هنا:\n'
        'https://github.com/murex-dev/murex-app/blob/main/lib/data/post_repository.dart',
    'image_path': null,
    'like_count': 12,
    'comment_count': 3,
    'post_likes': const [],
    'profiles': _people[1],
  },
  {
    'id': 'p1',
    'author_id': _me,
    'body':
        'أول منشور على MuRex، أخيرًا شغال. الستريك بقى حاجة بتتحس كل يوم، ودي الحاجة اللي كانت ناقصة.',
    'created_at': '2026-12-08T16:00:00Z',
    'like_count': 5,
    'comment_count': 4,
    'deleted_at': null,
    'profiles': _p(_me, 'عبد الرحمن', 'abdo'),
    'post_likes': [
      {'profiles': _p('22222222-2222-2222-2222-222222222222', 'سارة عبد الله', 'sara')},
      {'profiles': _p('44444444-4444-4444-4444-444444444444', 'نور الدين', 'nour')},
    ],
  },
  {
    'id': 'p2',
    'author_id': '22222222-2222-2222-2222-222222222222',
    'body':
        'خلصت أول نسخة من صفحة المشاريع، وحبيت إن الحالة (فكرة / شغال عليه / خلص) باينة من غير ما تفتح المشروع.',
    'created_at': '2026-12-07T16:00:00Z',
    'like_count': 9,
    'comment_count': 1,
    'deleted_at': null,
    'profiles': _p('22222222-2222-2222-2222-222222222222', 'سارة عبد الله', 'sara'),
    'post_likes': [
      {'profiles': _p(_me, 'عبد الرحمن', 'abdo')},
    ],
  },
  {
    'id': 'p3',
    'author_id': '44444444-4444-4444-4444-444444444444',
    'body': 'شريط الشهر بقى أوضح بكتير بعد التعديل.',
    'created_at': '2026-12-06T16:00:00Z',
    'like_count': 3,
    'comment_count': 0,
    'deleted_at': null,
    'profiles': _p('44444444-4444-4444-4444-444444444444', 'نور الدين', 'nour'),
    'post_likes': [],
  },
];

final _comments = [
  {
    'id': 'c1',
    'post_id': 'p1',
    'author_id': '22222222-2222-2222-2222-222222222222',
    'parent_comment_id': null,
    'body': 'أخيرًا! شكل الهوم بقى له معنى، والستريك واضح من أول نظرة.',
    'like_count': 4,
    'created_at': '2026-12-08T16:10:00Z',
    'profiles': _p('22222222-2222-2222-2222-222222222222', 'سارة عبد الله', 'sara'),
  },
  {
    'id': 'c2',
    'post_id': 'p1',
    'author_id': _me,
    'parent_comment_id': 'c1',
    'body': 'الستريك هو اللي ماسك الفكرة كلها، أي حاجة تانية بتبني عليه.',
    'like_count': 2,
    'created_at': '2026-12-08T16:14:00Z',
    'profiles': _p(_me, 'عبد الرحمن', 'abdo'),
  },
  {
    'id': 'c3',
    'post_id': 'p1',
    'author_id': '44444444-4444-4444-4444-444444444444',
    'parent_comment_id': 'c1',
    'body': 'نفس الملاحظة، شريط الشهر بقى مقروء.',
    'like_count': 1,
    'created_at': '2026-12-08T16:20:00Z',
    'profiles': _p('44444444-4444-4444-4444-444444444444', 'نور الدين', 'nour'),
  },
  {
    'id': 'c4',
    'post_id': 'p1',
    'author_id': '55555555-5555-5555-5555-555555555555',
    'parent_comment_id': null,
    'body': 'مستنيين البروفايل الجديد، بالتوفيق.',
    'like_count': 0,
    'created_at': '2026-12-08T16:30:00Z',
    'profiles': _p('55555555-5555-5555-5555-555555555555', 'كريم مصطفى', 'karim'),
  },
];

final _projects = [
  {
    'id': 'pr1',
    'owner_id': _people[1]['id'],
    'name': 'MuRex',
    'technologies': ['Flutter', 'Supabase'],
    'status': 'in_progress',
    'cover_path': null,
  },
  {
    'id': 'pr2',
    'owner_id': _people[2]['id'],
    'name': 'Streak Kit',
    'technologies': ['Dart'],
    'status': 'completed',
    'cover_path': null,
  },
];

final _achievements = [
  {
    'awarded_at': '2026-12-01T10:00:00Z',
    'achievements': {'title': 'أول منشور'},
  },
  {
    'awarded_at': '2026-12-04T10:00:00Z',
    'achievements': {'title': '7 أيام ستريك'},
  },
];

Future<HttpServer> _serve() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((req) async {
    try {
      await utf8.decoder.bind(req).join();
    } catch (_) {}
    final path = req.uri.path;
    final query = req.uri.query;
    final single = RegExp(r'(^|&)id=eq\.').hasMatch(query);
    dynamic body;
    if (path.startsWith('/auth/v1/token')) {
      body = {
        'access_token': _jwt(),
        'token_type': 'bearer',
        'expires_in': 7200,
        'expires_at': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 7200,
        'refresh_token': 'r1',
        'user': _user,
      };
    } else if (path.startsWith('/auth/v1/user')) {
      body = _user;
    } else if (path.startsWith('/rest/v1/stories')) {
      body = _stories;
    } else if (path.startsWith('/rest/v1/profile_cards')) {
      body = _profileCards;
    } else if (path.startsWith('/rest/v1/follows')) {
      body = [];
    } else if (path.startsWith('/rest/v1/posts')) {
      body = single ? _posts.first : _posts;
    } else if (path.startsWith('/rest/v1/comments')) {
      body = _comments;
    } else if (path.startsWith('/rest/v1/profiles')) {
      body = single ? _meProfile : _people;
    } else if (path.startsWith('/rest/v1/projects')) {
      body = _projects;
    } else if (path.startsWith('/rest/v1/user_achievements')) {
      body = _achievements;
    } else if (path.startsWith('/rest/v1/streaks')) {
      body = {'user_id': _me, 'current_streak': 3, 'best_streak': 7};
    } else if (path.startsWith('/rest/v1/streak_activities')) {
      body = [
        {'activity_date': '2026-12-02'},
        {'activity_date': '2026-12-03'},
        {'activity_date': '2026-12-08'},
      ];
    } else {
      body = [];
    }
    req.response.headers.contentType = ContentType.json;
    if (body is List) {
      req.response.headers.set('content-range',
          body.isEmpty ? '0-0/0' : '0-${body.length - 1}/${body.length}');
    }
    req.response.write(jsonEncode(body));
    await req.response.close();
  });
  return server;
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await loader.load();
}

class _NoKeepAlive extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)..idleTimeout = Duration.zero;
}

Widget _app(Widget? home, {GoRouter? router}) {
  final theme = AppTheme.themeFor(brightness: Brightness.light, isArabic: true);
  const delegates = [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];
  if (router != null) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: theme,
      locale: const Locale('ar'),
      localizationsDelegates: delegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    );
  }
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    locale: const Locale('ar'),
    localizationsDelegates: delegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home!,
  );
}

void main() {
  late HttpServer server;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = _NoKeepAlive();
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await _font('Cairo', '/tmp/fonts/Cairo.ttf');
    await _font('JetBrainsMono', '/tmp/fonts/JetBrainsMono.ttf');
    await _font('MaterialIcons',
        '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    server = await _serve();
    await Supabase.initialize(
      url: 'http://127.0.0.1:${server.port}',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJyb2xlIjoiYW5vbiJ9.x',
      authOptions:
          FlutterAuthClientOptions(localStorage: const EmptyLocalStorage()),
    );
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await Supabase.instance.client.auth.recoverSession(jsonEncode({
      'access_token': _jwt(),
      'refresh_token': 'r1',
      'token_type': 'bearer',
      'expires_in': 7200,
      'expires_at': now + 7200,
      'user': _user,
    }));
  });

  tearDownAll(() async => server.close(force: true));

  Future<void> shot(WidgetTester tester, Widget app, String name) async {
    HttpOverrides.global = _NoKeepAlive();
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
  }


  testWidgets('home', (tester) async {
    await shot(
        tester,
        ProviderScope(
          child: _app(
            null,
            router: GoRouter(initialLocation: '/home', routes: [
              GoRoute(
                  path: '/home',
                  builder: (context, state) =>
                      const AppShell(child: HomeScreen())),
              GoRoute(path: '/explore', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/create', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/circles', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/profile', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/messages', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/notifications', builder: (context, state) => const SizedBox()),
            ]),
          ),
        ),
        'home');
  });

  testWidgets('home bottom', (tester) async {
    HttpOverrides.global = _NoKeepAlive();
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: _app(
        null,
        router: GoRouter(initialLocation: '/home', routes: [
          GoRoute(
              path: '/home',
              builder: (context, state) => const AppShell(child: HomeScreen())),
          GoRoute(path: '/explore', builder: (context, state) => const SizedBox()),
          GoRoute(path: '/create', builder: (context, state) => const SizedBox()),
          GoRoute(path: '/circles', builder: (context, state) => const SizedBox()),
          GoRoute(path: '/profile', builder: (context, state) => const SizedBox()),
          GoRoute(path: '/messages', builder: (context, state) => const SizedBox()),
          GoRoute(path: '/notifications', builder: (context, state) => const SizedBox()),
        ]),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.drag(find.byType(ListView).first, const Offset(0, -2600));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('shots/home_bottom.png'));
  });

  testWidgets('explore', (tester) async {
    HttpOverrides.global = _NoKeepAlive();
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        ProviderScope(
          child: _app(
            null,
            router: GoRouter(initialLocation: '/explore', routes: [
              GoRoute(
                  path: '/explore',
                  builder: (context, state) =>
                      const AppShell(child: ExploreScreen())),
              GoRoute(path: '/home', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/create', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/circles', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/profile', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/messages', builder: (context, state) => const SizedBox()),
              GoRoute(path: '/notifications', builder: (context, state) => const SizedBox()),
            ]),
          ),
        ));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('shots/explore.png'));
    // mid-scroll: the create button should be out of the way
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
    await tester.pump(const Duration(milliseconds: 260));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('shots/explore_scrolling.png'));
    // the true end of the list, after it settles
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.pump(const Duration(milliseconds: 700));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('shots/explore_bottom.png'));
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('composer', (tester) async {
    await shot(
        tester, ProviderScope(child: _app(const CreatePostScreen())), 'composer');
  });

  testWidgets('post', (tester) async {
    await shot(tester,
        ProviderScope(child: _app(const PostDetailsScreen(postId: 'p1'))), 'post');
  });

  testWidgets('signup city', (tester) async {
    HttpOverrides.global = _NoKeepAlive();
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(child: _app(const SignUpScreen())));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -470));
    await tester.pump(const Duration(milliseconds: 400));
    // pick a specialty so the render proves the selected state
    await tester.tap(find.text('مطور'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('shots/signup_city.png'));
  });
}
