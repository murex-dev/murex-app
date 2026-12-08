import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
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
  /// 0 chat, 1 explore, 2 home (the mark), 3 events, 4 profile.
  static const _routes = [
    '/messages',
    '/explore',
    '/home',
    '/events',
    '/profile',
  ];

  int _selectedIndex(String path) {
    final index = _routes.indexOf(path);
    return index < 0 ? 2 : index;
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
        actions: [
          MurexTopBarAction(
            icon: Icons.add_rounded,
            filled: true,
            tooltip: 'اكتب بوست',
            onPressed: () => context.push('/create'),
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
      body: widget.child,
      bottomNavigationBar: MurexBottomBar(
        index: _selectedIndex(path),
        onSelect: (index) => context.go(_routes[index]),
      ),
    );
  }
}
