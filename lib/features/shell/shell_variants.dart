import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';
import '../auth/auth_provider.dart';
import '../streak/streak_chip.dart';

/// Three directions for the top of the app, built as real screens rather than
/// mockups, so the choice can be made on the thing itself.
///
/// The bar the app had was a floating card the width of the screen. All three
/// below are different answers to "what belongs above the content at all",
/// not variations on that card:
///
///  * [NoBarShell]    nothing above the content: a small floating capsule
///                    carries the actions and the page starts at the very top.
///  * [SlimBarShell]  a single hairline row, no surface, no shadow, four
///                    objects and nothing else.
///  * [LargeHeaderShell] a header that is part of the page: it opens tall and
///                    collapses into a slim row as the page scrolls.

Color _tint(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? AppColors.darkTint
    : AppColors.lightTint;

Color _surface(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF171C2C)
    : Colors.white;

Color _line(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF2A3147)
    : const Color(0xFFE9EDFB);

Color _ink(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFFF2F4FA)
    : const Color(0xFF1B2130);

Widget _action(
  BuildContext context, {
  required IconData icon,
  required String tooltip,
  required VoidCallback onPressed,
  double size = 20,
}) {
  return IconButton(
    onPressed: onPressed,
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: size, color: _ink(context)),
  );
}

/// A: nothing above the page. The actions ride in one small capsule in the
/// corner, and the content owns the top of the screen.
class NoBarShell extends StatelessWidget {
  const NoBarShell({
    super.key,
    required this.child,
    required this.bottomBar,
  });

  final Widget child;
  final Widget bottomBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: _tint(context),
      extendBody: true,
      body: Stack(
        children: [
          // the actions float, so the page clears their band and keeps the
          // rest of the top of the screen for itself
          Padding(
            padding: const EdgeInsets.only(top: 50),
            child: child,
          ),
          PositionedDirectional(
            top: 8,
            end: 12,
            child: _Capsule(
              children: [
                const AppLogo(size: 20),
                const SizedBox(width: 8),
                const StreakChip(quiet: true),
                const SizedBox(width: 2),
                _action(
                  context,
                  icon: Icons.chat_bubble_outline_rounded,
                  tooltip: l10n.messages,
                  onPressed: () => context.push('/messages'),
                  size: 18,
                ),
                _action(
                  context,
                  icon: Icons.notifications_outlined,
                  tooltip: l10n.notifications,
                  onPressed: () => context.push('/notifications'),
                  size: 18,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: bottomBar,
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
      decoration: BoxDecoration(
        color: _surface(context).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line(context)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B2130).withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// B: one hairline row. No card, no shadow, no wordmark: the mark, the streak,
/// two actions, and a line under them that is the only thing separating the
/// bar from the page.
class SlimBarShell extends StatelessWidget {
  const SlimBarShell({
    super.key,
    required this.child,
    required this.bottomBar,
  });

  final Widget child;
  final Widget bottomBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: _tint(context),
      extendBody: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(46),
        child: Container(
          padding: const EdgeInsetsDirectional.only(start: 16, end: 6),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: _line(context))),
          ),
          child: Row(
            children: [
              const AppLogo(size: 22),
              const SizedBox(width: 8),
              Text(
                'MuRex',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: _ink(context),
                  letterSpacing: 0.2,
                ),
              ),
              const Spacer(),
              const StreakChip(quiet: true),
              _action(
                context,
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: l10n.messages,
                onPressed: () => context.push('/messages'),
              ),
              _action(
                context,
                icon: Icons.notifications_outlined,
                tooltip: l10n.notifications,
                onPressed: () => context.push('/notifications'),
              ),
            ],
          ),
        ),
      ),
      body: child,
      bottomNavigationBar: bottomBar,
    );
  }
}

/// C: a header that belongs to the page. It opens tall with the mark and the
/// person's name, and collapses to a slim row as the page scrolls, so the top
/// of the screen is spent on the person while they are at the top and given
/// back to the content the moment they move.
class LargeHeaderShell extends ConsumerWidget {
  const LargeHeaderShell({
    super.key,
    required this.child,
    required this.bottomBar,
  });

  final Widget child;
  final Widget bottomBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(myProfileProvider).valueOrNull;
    final rawName = (profile?['display_name'] as String?)?.trim() ?? '';
    final username = (profile?['username'] as String?)?.trim() ?? '';
    // a display name is what the person chose to be called; a bare username is
    // a handle, and a handle is not a greeting
    final name = rawName.isNotEmpty && rawName != username ? rawName : '';
    final greeting = name.isEmpty ? l10n.t('helloNoName') : l10n.t('helloThere');
    // the tall header has to grow with the phone's text size, or the greeting
    // climbs into the toolbar row and the two print on top of each other
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);

    return Scaffold(
      backgroundColor: _tint(context),
      extendBody: true,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            pinned: true,
            expandedHeight: 132 + (scale - 1.0) * 72,
            elevation: 0,
            // the header is the page's own colour, so it reads as the top of
            // the page rather than a band laid over it; the only separation is
            // a soft shadow that appears once content scrolls underneath
            scrolledUnderElevation: 2,
            shadowColor: const Color(0xFF1B2130).withValues(alpha: 0.10),
            backgroundColor: _tint(context),
            surfaceTintColor: Colors.transparent,
            titleSpacing: 18,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogo(size: 20),
                const SizedBox(width: 7),
                Text(
                  'MuRex',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: _ink(context),
                  ),
                ),
              ],
            ),
            actions: [
              const StreakChip(quiet: true),
              _action(
                context,
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: l10n.messages,
                onPressed: () => context.push('/messages'),
              ),
              _action(
                context,
                icon: Icons.notifications_outlined,
                tooltip: l10n.notifications,
                onPressed: () => context.push('/notifications'),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              expandedTitleScale: 1,
              titlePadding: EdgeInsets.zero,
              title: const SizedBox.shrink(),
              background: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // one line at every text scale: the greeting and the
                      // name share a single paragraph that ends in an ellipsis,
                      // so it can never wrap into the toolbar row
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: greeting,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: _ink(context),
                              ),
                            ),
                            if (name.isNotEmpty)
                              TextSpan(
                                text: ' $name',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.brandViolet,
                                ),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 22),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
        body: child,
      ),
      bottomNavigationBar: bottomBar,
    );
  }
}
