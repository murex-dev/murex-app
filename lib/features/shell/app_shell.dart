import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'murex_bottom_bar.dart';
import 'shell_variants.dart';

/// Main shell (spec §7): top bar with logo + notifications,
/// bottom navigation with the five sections, body is the active route.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    super.key,
    required this.child,
    this.topBarVariant = defaultTopBarVariant,
  });

  final Widget child;

  /// Which top-of-app direction this shell draws. The chosen one is
  /// [defaultTopBarVariant]; the parameter exists so the alternatives can be
  /// built and looked at on the real screens.
  final String topBarVariant;

  static const String defaultTopBarVariant = 'N';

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



  int _selectedIndex(String path) {
    final index = _routes.indexOf(path);
    return index < 0 ? 0 : index;
  }

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final bottomBar = MurexBottomBar(
      index: _selectedIndex(path),
      onSelect: (index) {
        // the middle slot is the create action, not a page
        if (index == 2) {
          context.push('/create');
          return;
        }
        context.go(_routes[index]);
      },
    );

    switch (widget.topBarVariant) {
      case 'S':
        return SlimBarShell(bottomBar: bottomBar, child: widget.child);
      case 'L':
        return LargeHeaderShell(bottomBar: bottomBar, child: widget.child);
      default:
        return NoBarShell(bottomBar: bottomBar, child: widget.child);
    }
  }
}
