import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';
import 'murex_bottom_bar.dart';

/// Main shell (spec §7): top bar with logo + notifications,
/// bottom navigation with the five sections, body is the active route.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  /// 0 chat, 1 explore, 2 home (the mark), 3 circles, 4 profile.
  static const _routes = [
    '/notifications',
    '/explore',
    '/home',
    '/circles',
    '/profile',
  ];

  int _selectedIndex(String path) {
    final index = _routes.indexOf(path);
    return index < 0 ? 2 : index;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final path = GoRouterState.of(context).uri.path;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 28),
            const SizedBox(width: 8),
            Text(
              'MuRex',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: l10n.notifications,
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      // the bar floats over the page, so the page clears it itself
      extendBody: true,
      body: Stack(
        children: [
          child,
          // create floats above the bar and stays with the page as it scrolls
          PositionedDirectional(
            start: 18,
            bottom: 96,
            child: _ComposeFab(onTap: () => context.push('/create')),
          ),
        ],
      ),
      bottomNavigationBar: MurexBottomBar(
        index: _selectedIndex(path),
        onSelect: (index) {
          if (index == 0) {
            context.push('/notifications');
          } else {
            context.go(_routes[index]);
          }
        },
        labels: [
          l10n.messages,
          l10n.explore,
          l10n.home,
          l10n.circles,
          l10n.profile,
        ],
      ),
    );
  }
}

/// The composer, as a floating button above the bar: the mark belongs to home
/// now, so writing a post gets its own control that never scrolls away.
class _ComposeFab extends StatelessWidget {
  const _ComposeFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.brandGradient,
            boxShadow: [
              BoxShadow(
                color: AppColors.brandViolet.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}
