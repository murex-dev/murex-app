import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
  /// The create button steps aside while the list moves, so it never rests on
  /// someone's row, and comes back when the list settles.
  bool _fabVisible = true;
  Timer? _idle;

  void _hideFab() {
    _idle?.cancel();
    if (_fabVisible) setState(() => _fabVisible = false);
  }

  void _showFabSoon() {
    _idle?.cancel();
    _idle = Timer(const Duration(milliseconds: 450), () {
      if (mounted && !_fabVisible) setState(() => _fabVisible = true);
    });
  }

  @override
  void dispose() {
    _idle?.cancel();
    super.dispose();
  }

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
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: l10n.notifications,
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      // the bar floats over the page, so the page clears it itself
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          // ScrollUpdateNotification carries the delta for every frame of a
          // drag, so the button steps aside on the first movement rather than
          // waiting for a direction change that a single-fling drag may never
          // report.
          if (notification is ScrollUpdateNotification) {
            final delta = notification.scrollDelta ?? 0;
            if (delta > 1) {
              _hideFab();
            } else if (delta < -1) {
              _hideFab();
            }
          } else if (notification is UserScrollNotification &&
              notification.direction != ScrollDirection.idle) {
            _hideFab();
          } else if (notification is ScrollEndNotification) {
            _showFabSoon();
          }
          return false;
        },
        child: Stack(
          children: [
            widget.child,
            PositionedDirectional(
              start: 18,
              // The bar is 62 high with its own 12 bottom inset, so 128 keeps
              // the button clear of the bar instead of resting on its edge.
              bottom: 128,
              child: IgnorePointer(
                ignoring: !_fabVisible,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 200),
                  offset: _fabVisible ? Offset.zero : const Offset(0, 0.4),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _fabVisible ? 1 : 0,
                    child: _ComposeFab(onTap: () => context.push('/create')),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: MurexBottomBar(
        index: _selectedIndex(path),
        onSelect: (index) => context.go(_routes[index]),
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
