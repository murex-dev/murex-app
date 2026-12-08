import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';
import 'murex_bottom_bar.dart';

/// Main shell (spec §7): top bar with logo + notifications,
/// bottom navigation with the five sections, body is the active route.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// 0 chat, 1 explore, 2 home (the mark), 3 circles, 4 profile.
  static const _routes = [
    '/messages',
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
  Widget build(BuildContext context) {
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
          // Writing a post used to be a button floating over the list, which
          // put it on top of someone's row. In the top bar it covers nothing
          // and stays reachable from every tab.
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: AppColors.brandViolet,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.add_rounded),
              tooltip: 'اكتب بوست',
              onPressed: () => context.push('/create'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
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
