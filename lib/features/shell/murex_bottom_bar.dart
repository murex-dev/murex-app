import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';

/// The app's own bottom bar.
///
/// The MuRex mark is the middle item and it *is* home, so the plain home tab is
/// gone. Chat, explore, the mark, circles and profile fill the five slots, the
/// indicator travels between the four tabs, and creating a post is a floating
/// button above the bar instead of a tab.
class MurexBottomBar extends StatelessWidget {
  const MurexBottomBar({
    super.key,
    required this.index,
    required this.onSelect,
    required this.labels,
  });

  /// 0 chat, 1 explore, 2 home (the mark), 3 circles, 4 profile.
  final int index;
  final ValueChanged<int> onSelect;
  final List<String> labels;

  static const _icons = [
    (Icons.forum_outlined, Icons.forum_rounded),
    (Icons.explore_outlined, Icons.explore_rounded),
    (Icons.home_outlined, Icons.home_rounded),
    (Icons.group_outlined, Icons.group_rounded),
    (Icons.person_outline_rounded, Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: SizedBox(
        height: 72,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                height: 62,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1B2130).withValues(alpha: 0.10),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slot = constraints.maxWidth / 5;
                    return Stack(
                      children: [
                        // the mark is home, so it carries its own state and the
                        // travelling pill only serves the four tabs
                        if (index != 2)
                          AnimatedPositionedDirectional(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            start: index * slot,
                            top: 7,
                            child: Container(
                              width: slot,
                              height: 48,
                              alignment: Alignment.center,
                              child: Container(
                                width: slot * 0.62,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: AppColors.brandViolet
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        Row(
                          children: [
                            for (var i = 0; i < 2; i++)
                              _BarItem(
                                width: slot,
                                label: labels[i],
                                icon: _icons[i].$1,
                                activeIcon: _icons[i].$2,
                                active: index == i,
                                onTap: () => onSelect(i),
                              ),
                            SizedBox(
                              width: slot,
                              child: Center(
                                child: _HomeMark(
                                  active: index == 2,
                                  onTap: () => onSelect(2),
                                ),
                              ),
                            ),
                            for (var i = 3; i < 5; i++)
                              _BarItem(
                                width: slot,
                                label: labels[i],
                                icon: _icons[i].$1,
                                activeIcon: _icons[i].$2,
                                active: index == i,
                                onTap: () => onSelect(i),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Home, worn as the mark: raised out of the bar, and filled when it is the
/// page you are on.
class _HomeMark extends StatelessWidget {
  const _HomeMark({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: const Offset(0, -14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: active ? 54 : 50,
            height: active ? 54 : 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.brandGradient,
              boxShadow: [
                BoxShadow(
                  color: AppColors.brandViolet
                      .withValues(alpha: active ? 0.42 : 0.28),
                  blurRadius: active ? 20 : 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: active ? 36 : 34,
                height: active ? 36 : 34,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Center(child: AppLogo(size: active ? 23 : 21)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.width,
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.active,
    required this.onTap,
  });

  final double width;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: active ? 1.08 : 1,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Icon(
                  active ? activeIcon : icon,
                  size: 21,
                  color:
                      active ? AppColors.brandViolet : const Color(0xFF8A93A8),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style:
                    (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
                        .copyWith(
                  fontSize: 9.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color:
                      active ? AppColors.brandViolet : const Color(0xFF9AA3B7),
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
