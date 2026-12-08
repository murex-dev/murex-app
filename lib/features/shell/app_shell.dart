import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../streak/streak_chip.dart';
import 'murex_bottom_bar.dart';
import 'murex_top_bar.dart';

/// Main shell (spec §7): top bar with logo + notifications,
/// bottom navigation with the five sections, body is the active route.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// Home, explore, create in the middle, profile. Messages moved up to the
  /// top bar. Jobs and gigs takes the fourth slot once that section exists.
  static const _routes = [
    '/home',
    '/explore',
    '/create',
    '/jobs',
    '/profile',
  ];

  /// 'A': the mark alone, a quiet warm streak chip beside it, actions trailing.
  /// 'B': the bar as it is, and the streak moves onto the page under it.
  static const String _topBarVariant = 'A';

  int _selectedIndex(String path) {
    final index = _routes.indexOf(path);
    return index < 0 ? 0 : index;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final path = GoRouterState.of(context).uri.path;

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkTint
          : AppColors.lightTint,
      appBar: MurexTopBar(
        showMark: true,
        showWordmark: _topBarVariant == 'B',
        actions: [
          // the streak is the promise of the product: visible from every tab
          if (_topBarVariant == 'A') const StreakChip(quiet: true),
          MurexTopBarAction(
            icon: Icons.chat_bubble_outline_rounded,
            tooltip: l10n.messages,
            onPressed: () => context.push('/messages'),
          ),
          MurexTopBarAction(
            icon: Icons.notifications_outlined,
            tooltip: l10n.notifications,
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      // the bar floats over the page, so the page clears it itself
      extendBody: true,
      body: _topBarVariant == 'B'
          ? Column(
              children: [
                // the streak lives on the page now, where the daily task is
                const Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(16, 0, 16, 4),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: StreakChip(),
                  ),
                ),
                Expanded(child: widget.child),
              ],
            )
          : widget.child,
      bottomNavigationBar: MurexBottomBar(
        index: _selectedIndex(path),
        onSelect: (index) {
          // the middle slot is the create action, not a page
          if (index == 2) {
            context.push('/create');
            return;
          }
          context.go(_routes[index]);
        },
      ),
    );
  }
}
