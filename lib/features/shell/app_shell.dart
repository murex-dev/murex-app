import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_provider.dart';
import 'murex_bottom_bar.dart';
import 'shell_variants.dart';

/// Main shell (spec §7): the header, the page, and the floating bar.
///
/// The bar opens onto the two halves of the market rather than onto a feed:
/// بشتغل for the person who does the work, بشغّل for the person who needs it
/// done. Messages and the account sit to their right, and the middle slot is
/// an action whose meaning depends on which side the signed-in person is on.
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

  static const String defaultTopBarVariant = 'L';

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _routes = [
    '/provider',
    '/client',
    '/create',
    '/messages',
    '/profile',
  ];

  /// Which slot stays lit for a path. Sub-pages of a section keep their
  /// section lit, so the bar never looks like it lost its place.
  int _selectedIndex(String path) {
    if (path.startsWith('/client') ||
        path.startsWith('/jobs') ||
        path.startsWith('/favourites')) {
      return 1;
    }
    if (path.startsWith('/messages') ||
        path.startsWith('/conversation') ||
        path.startsWith('/chat-person')) {
      return 3;
    }
    if (path.startsWith('/profile') ||
        path.startsWith('/edit-profile') ||
        path.startsWith('/settings') ||
        path.startsWith('/plans') ||
        path.startsWith('/achievements') ||
        path.startsWith('/streak')) {
      return 4;
    }
    return 0;
  }

  /// The middle slot is an action, not a page: a client publishes an
  /// opportunity, a talent goes to the opportunities they can bid on.
  Future<void> _create() async {
    var business = false;
    try {
      final profile = await ref.read(myProfileProvider.future);
      business = (profile?['account_type'] as String?) == 'business';
    } catch (_) {
      business = false;
    }
    if (!mounted) return;
    context.push(business ? '/jobs/new' : '/jobs');
  }

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final bottomBar = MurexBottomBar(
      index: _selectedIndex(path),
      onSelect: (index) {
        if (index == 2) {
          _create();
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
