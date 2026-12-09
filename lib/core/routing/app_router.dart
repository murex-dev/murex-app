import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import '../../features/client/client_screen.dart';
import '../../features/plans/plans_screen.dart';
import '../../features/provider/provider_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/active_role.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import '../services/auth_service.dart';
import '../services/secure_storage.dart';
import '../services/supabase_client.dart';
import '../../features/auth/choose_role_screen.dart';
import '../../features/auth/complete_profile_screen.dart';
import '../../features/auth/email_verification_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/reset_password_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/messages/conversation_person_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/jobs/jobs_screen.dart';
import '../../features/jobs/job_detail_screen.dart';
import '../../features/jobs/new_job_screen.dart';
import '../../features/posts/post_details_screen.dart';
import '../../features/messages/conversation_screen.dart';
import '../../features/messages/messages_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/profile/connections_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/projects/projects_screen.dart';
import '../../features/profile/user_profile_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/setup/setup_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/streak/streak_screen.dart';
import '../../core/localization/app_localizations.dart';
import '../../features/projects/new_project_screen.dart';
import '../ui/snack.dart';

/// Owns the navigation state the router redirects on:
/// onboarding done?, signed in? Listens to Supabase auth changes.
class RouterNotifier extends ChangeNotifier {
  bool _onboardingDone;
  bool _roleChosen;
  bool _isSignedIn;
  bool _recoveringPassword = false;
  bool _profileComplete = true;
  bool _emailJustConfirmed = false;
  StreamSubscription<AuthState>? _subscription;
  StreamSubscription<Uri>? _linkSubscription;

  RouterNotifier({required bool onboardingDone, bool roleChosen = false})
      : _onboardingDone = onboardingDone,
        _roleChosen = roleChosen,
        _isSignedIn = SupabaseService.isSignedIn {
    if (SupabaseService.isInitialized) {
      _subscription =
          SupabaseService.client.auth.onAuthStateChange.listen((state) {
        var changed = false;
        if (state.event == AuthChangeEvent.passwordRecovery &&
            !_recoveringPassword) {
          _recoveringPassword = true;
          changed = true;
        }
        final signedIn = SupabaseService.isSignedIn;
        if (signedIn != _isSignedIn) {
          _isSignedIn = signedIn;
          changed = true;
        }
        if (changed) notifyListeners();
        if (changed && signedIn) _refreshProfileState();
      });
    }
    _listenForAuthLinks();
    if (SupabaseService.isInitialized && SupabaseService.isSignedIn) {
      _refreshProfileState();
    }
  }

  /// A signed-in user with no username or display name still has to finish the
  /// profile before the app is usable.
  Future<void> _refreshProfileState() async {
    if (!SupabaseService.isInitialized || !SupabaseService.isSignedIn) {
      _profileComplete = true;
      return;
    }
    try {
      final complete = await AuthService().isProfileComplete();
      if (complete != _profileComplete) {
        _profileComplete = complete;
        notifyListeners();
      }
    } catch (_) {
      // a failed check must not trap the user on the profile screen
    }
  }

  /// Auth emails and the Google flow come back to
  /// [AppConstants.authRedirectUrl]. supabase_flutter signs the user in from
  /// that URL by itself; this listener only decides what the app shows: the
  /// new-password screen for a recovery link, a clear confirmation otherwise.
  void _listenForAuthLinks() {
    try {
      _linkSubscription = AppLinks().uriLinkStream.listen(
        (uri) {
          if (uri.scheme != 'com.murex.app' || uri.host != 'auth-callback') {
            return;
          }
          final type = uri.queryParameters['type'];
          if (type == 'recovery') {
            _recoveringPassword = true;
            notifyListeners();
          } else if (type == 'signup') {
            _emailJustConfirmed = true;
            notifyListeners();
          }
          // an OAuth return carries no type: the auth event handles it
        },
        onError: (Object error) => debugPrint('MuRex auth link: $error'),
      );
    } catch (error) {
      // never take the app down because the link plugin is unavailable
      debugPrint('MuRex auth link listener unavailable: $error');
    }
  }

  bool get onboardingDone => _onboardingDone;

  /// False until the person has answered بتشتغل ولا بتشغّل. Nothing else in
  /// the app opens before that.
  bool get roleChosen => _roleChosen;

  Future<void> markRoleChosen() async {
    if (_roleChosen) return;
    _roleChosen = true;
    notifyListeners();
    try {
      await SecureStorage.writeBool('role_chosen', true);
    } catch (_) {
      // the session keeps the answer even if the store cannot
    }
  }
  bool get isSignedIn => _isSignedIn;

  bool get isProfileComplete => _profileComplete;

  /// Called once the profile is saved, so the router lets the user through
  /// without waiting for another round trip.
  void markProfileComplete() {
    if (_profileComplete) return;
    _profileComplete = true;
    notifyListeners();
  }

  /// True from the moment a password-recovery link opens the app until the
  /// user actually sets a new password.
  bool get isRecoveringPassword => _recoveringPassword;

  /// True right after an email confirmation link opened the app; the home
  /// screen shows the confirmation once and clears it.
  bool get emailJustConfirmed => _emailJustConfirmed;

  void endPasswordRecovery() {
    if (!_recoveringPassword) return;
    _recoveringPassword = false;
    notifyListeners();
  }

  void acknowledgeEmailConfirmed() => _emailJustConfirmed = false;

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
    _linkSubscription?.cancel();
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

  // 2b. A password-recovery link opened the app: the user sets a new password
  // before anything else, even though the link already gave them a session.
  if (notifier.isRecoveringPassword) {
    return location == '/reset-password' ? null : '/reset-password';
  }

  // 2c. Signed in but the profile has no username or display name yet: finish
  // the profile first (verify-email and reset-password stay reachable).
  if (notifier.isSignedIn &&
      !notifier.isProfileComplete &&
      location != '/complete-profile' &&
      location != '/verify-email' &&
      location != '/reset-password') {
    return '/complete-profile';
  }

  // 2d. Signed in with a profile but no role yet: the question comes first,
  // and there is no skip.
  if (notifier.isSignedIn &&
      notifier.isProfileComplete &&
      !notifier.roleChosen &&
      location != '/choose-role' &&
      location != '/verify-email' &&
      location != '/reset-password') {
    return '/choose-role';
  }
  if (location == '/choose-role' && notifier.roleChosen) {
    return '/provider';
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
    return '/provider';
  }
  if (location == '/splash' ||
      location == '/onboarding' ||
      location == '/setup') {
    return '/provider';
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);
  return GoRouter(
    initialLocation: '/splash',
    // a toast leaves with the screen that raised it
    observers: [SnackClearObserver()],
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
      GoRoute(
        path: '/choose-role',
        builder: (context, state) => const ChooseRoleScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/provider',
            builder: (context, state) => const ProviderScreen(),
          ),
          GoRoute(
            path: '/client',
            builder: (context, state) => const ClientScreen(),
          ),
          GoRoute(
            path: '/messages',
            builder: (context, state) => const MessagesList(),
          ),

          GoRoute(
            path: '/chat-person/:id',
            builder: (context, state) => ConversationPersonScreen(
              userId: state.pathParameters['id'] ?? '',
              conversationId: state.uri.queryParameters['conversation'] ?? '',
            ),
          ),
          GoRoute(
            path: '/edit-profile',
            builder: (context, state) => const EditProfileScreen(),
          ),
          GoRoute(
            path: '/jobs',
            builder: (context, state) => const JobsScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/projects',
            builder: (context, state) => const ProjectsScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const NewProjectScreen(),
              ),
            ],
          ),
      GoRoute(
        path: '/plans',
            builder: (context, state) => const PlansScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/jobs/new',
        builder: (context, state) => const ClientRoleOnly(child: NewJobScreen()),
      ),
      GoRoute(
        path: '/jobs/:id',
        builder: (context, state) =>
            JobDetailScreen(jobId: state.pathParameters['id']!),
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
        path: '/connections/:id/:kind',
        builder: (context, state) => ConnectionsScreen(
          userId: state.pathParameters['id']!,
          kind: state.pathParameters['kind']!,
        ),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/streak',
        builder: (context, state) => const StreakScreen(),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchScreen(),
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
      // Retired destinations. Stories, circles and the post composer are
      // gone from the app; an old link lands on the surface that replaced
      // them instead of on "page not found".
      GoRoute(path: '/home', redirect: (_, __) => '/provider'),
      GoRoute(path: '/explore', redirect: (_, __) => '/client'),
      GoRoute(path: '/circles', redirect: (_, __) => '/client'),
      GoRoute(path: '/create', redirect: (_, __) => '/provider'),
      GoRoute(path: '/stories/create', redirect: (_, __) => '/provider'),
      GoRoute(path: '/stories/view/:id', redirect: (_, __) => '/provider'),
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


/// Posting an opportunity is the owner's action. A programmer who lands here
/// from an old link is sent to their own surface instead of being handed a
/// form that is not theirs.
class ClientRoleOnly extends ConsumerWidget {
  const ClientRoleOnly({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(activeRoleProvider);
    if (role == ActiveRole.client) return child;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) context.go('/provider');
    });
    return const SizedBox.shrink();
  }
}
