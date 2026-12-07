import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';
import '../constants/app_constants.dart';
import '../services/secure_storage.dart';
import '../services/supabase_client.dart';
import '../../features/auth/complete_profile_screen.dart';
import '../../features/auth/email_verification_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/reset_password_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/circles/circles_screen.dart';
import '../../features/posts/create_post_screen.dart';
import '../../features/explore/explore_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/posts/post_details_screen.dart';
import '../../features/messages/conversation_screen.dart';
import '../../features/messages/messages_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/user_profile_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/setup/setup_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/stories/create_story_screen.dart';
import '../../features/stories/story_viewer_screen.dart';
import '../../core/localization/app_localizations.dart';

/// Owns the navigation state the router redirects on:
/// onboarding done?, signed in? Listens to Supabase auth changes.
class RouterNotifier extends ChangeNotifier {
  bool _onboardingDone;
  bool _isSignedIn;
  StreamSubscription<AuthState>? _subscription;

  RouterNotifier({required bool onboardingDone})
      : _onboardingDone = onboardingDone,
        _isSignedIn = SupabaseService.isSignedIn {
    if (SupabaseService.isInitialized) {
      _subscription =
          SupabaseService.client.auth.onAuthStateChange.listen((_) {
        final signedIn = SupabaseService.isSignedIn;
        if (signedIn != _isSignedIn) {
          _isSignedIn = signedIn;
          notifyListeners();
        }
      });
    }
  }

  bool get onboardingDone => _onboardingDone;
  bool get isSignedIn => _isSignedIn;

  Future<void> markOnboardingDone() async {
    _onboardingDone = true;
    await SecureStorage.writeBool(StorageKeys.onboardingDone, true);
    notifyListeners();
  }

  /// Call after an explicit sign-in / sign-out so the router re-evaluates.
  void refreshAuth() {
    final signedIn = SupabaseService.isSignedIn;
    if (signedIn != _isSignedIn) {
      _isSignedIn = signedIn;
      notifyListeners();
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final routerNotifierProvider = ChangeNotifierProvider<RouterNotifier>(
  (ref) => RouterNotifier(onboardingDone: false),
);

const _authRoutes = {
  '/login',
  '/signup',
  '/forgot-password',
  '/reset-password',
  '/verify-email',
  '/complete-profile',
};

String? _redirect(RouterNotifier notifier, GoRouterState state) {
  final location = state.matchedLocation;

  // 1. No backend configured -> setup screen (never crash).
  if (!SupabaseService.isConfigured) {
    return location == '/setup' ? null : '/setup';
  }

  // 2. First run -> onboarding (shown once, spec §8).
  if (!notifier.onboardingDone) {
    if (location == '/onboarding' || location == '/splash') return null;
    return '/onboarding';
  }

  // 3. Signed out -> auth screens only.
  if (!notifier.isSignedIn) {
    if (_authRoutes.contains(location) || location == '/splash') return null;
    return '/login';
  }

  // 4. Signed in -> keep out of auth screens (except complete-profile
  // and verify-email, which are part of the flow) and splash/onboarding.
  if (_authRoutes.contains(location) &&
      location != '/complete-profile' &&
      location != '/verify-email') {
    return '/home';
  }
  if (location == '/splash' ||
      location == '/onboarding' ||
      location == '/setup') {
    return '/home';
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: (context, state) => _redirect(notifier, state),
    errorBuilder: (context, state) => const _NotFoundScreen(),
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/setup',
        builder: (context, state) => const SetupScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => const EmailVerificationScreen(),
      ),
      GoRoute(
        path: '/complete-profile',
        builder: (context, state) => const CompleteProfileScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/explore',
            builder: (context, state) => const ExploreScreen(),
          ),
          GoRoute(
            path: '/create',
            builder: (context, state) => const CreatePostScreen(),
          ),
          GoRoute(
            path: '/circles',
            builder: (context, state) => const CirclesScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/messages',
        builder: (context, state) => const MessagesScreen(),
      ),
      GoRoute(
        path: '/conversation/:id',
        builder: (context, state) =>
            ConversationScreen(conversationId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/post/:id',
        builder: (context, state) =>
            PostDetailsScreen(postId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/user/:id',
        builder: (context, state) =>
            UserProfileScreen(userId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/stories/create',
        builder: (context, state) => const CreateStoryScreen(),
      ),
      GoRoute(
        path: '/stories/view/:id',
        builder: (context, state) =>
            StoryViewerScreen(storyId: state.pathParameters['id']!),
      ),
    ],
  );
});

/// Simple "page not found" screen — never a dead end.
class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.t('noResultsYet'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.go('/home'),
              child: Text(l10n.home),
            ),
          ],
        ),
      ),
    );
  }
}
