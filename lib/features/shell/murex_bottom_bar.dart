import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';

/// The app's own bottom bar: a floating rounded surface above the bottom edge,
/// the MuRex mark raised in the middle as the composer, and an indicator that
/// travels between tabs instead of jumping.
class MurexBottomBar extends StatelessWidget {
  const MurexBottomBar({
    super.key,
    required this.index,
    required this.onSelect,
    required this.onCreate,
    required this.labels,
  });

  /// 0 home, 1 explore, 2 circles, 3 profile.
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onCreate;
  final List<String> labels;

  static const _icons = [
    (Icons.home_outlined, Icons.home_rounded),
    (Icons.explore_outlined, Icons.explore_rounded),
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
                    // the travelling indicator: slots 0,1 then the mark, then 2,3
                    final slotIndex = index < 2 ? index : index + 1;
                    return Stack(
                      children: [
                        AnimatedPositionedDirectional(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          start: slotIndex * slot,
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
                            // the centre slot belongs to the mark
                            SizedBox(
                              width: slot,
                              child: Center(
                                child: _ComposeButton(onTap: onCreate),
                              ),
                            ),
                            for (var i = 2; i < 4; i++)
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
                style: (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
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

/// The mark, raised out of the bar, is the composer.
class _ComposeButton extends StatelessWidget {
  const _ComposeButton({required this.onTap});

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
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.brandGradient,
              boxShadow: [
                BoxShadow(
                  color: AppColors.brandViolet.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Center(child: AppLogo(size: 22)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
