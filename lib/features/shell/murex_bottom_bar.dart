import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';

/// The floating bar: one white surface whose top edge is cut with a concave
/// notch, and the mark nested in that notch so the bar wraps it instead of
/// sitting a circle on top of a rectangle.
///
/// Icon-only items, two either side of the mark, and the selected state is a
/// dot under the icon rather than a coloured pill.
class MurexBottomBar extends StatelessWidget {
  const MurexBottomBar({
    super.key,
    required this.index,
    required this.onSelect,
  });

  /// 0 chat, 1 explore, 2 home (the mark), 3 circles, 4 profile.
  final int index;
  final ValueChanged<int> onSelect;

  static const _barHeight = 62.0;
  static const _notchRadius = 34.0;
  static const _markSize = 56.0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF171C2C) : Colors.white;
    final line = isDark ? const Color(0xFF2A3147) : const Color(0xFFE9EDFB);
    final iconColor =
        isDark ? const Color(0xFF9AA3BC) : const Color(0xFF9AA2B5);
    const activeColor = AppColors.brandViolet;

    const items = <(IconData, IconData)>[
      (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded),
      (Icons.explore_outlined, Icons.explore_rounded),
      (Icons.event_outlined, Icons.event_rounded),
      (Icons.person_outline_rounded, Icons.person_rounded),
    ];

    return Padding(
      // the bar floats: a margin under it and on both sides
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: SizedBox(
        height: _barHeight + 30,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SizedBox(
                height: _barHeight,
                child: CustomPaint(
                  painter: _NotchedBarPainter(
                    surface: surface,
                    border: line,
                    notchRadius: _notchRadius,
                    radius: 26,
                  ),
                  child: Row(
                    children: [
                      _Item(
                        icon: items[0].$1,
                        activeIcon: items[0].$2,
                        selected: index == 0,
                        color: iconColor,
                        activeColor: activeColor,
                        onTap: () => onSelect(0),
                      ),
                      _Item(
                        icon: items[1].$1,
                        activeIcon: items[1].$2,
                        selected: index == 1,
                        color: iconColor,
                        activeColor: activeColor,
                        onTap: () => onSelect(1),
                      ),
                      // the notch, and the room the mark needs inside it
                      const SizedBox(width: _notchRadius * 2),
                      _Item(
                        icon: items[2].$1,
                        activeIcon: items[2].$2,
                        selected: index == 3,
                        color: iconColor,
                        activeColor: activeColor,
                        onTap: () => onSelect(3),
                      ),
                      _Item(
                        icon: items[3].$1,
                        activeIcon: items[3].$2,
                        selected: index == 4,
                        color: iconColor,
                        activeColor: activeColor,
                        onTap: () => onSelect(4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // the mark, nested in the notch, half above the bar
            Positioned(
              bottom: _barHeight - _markSize / 2 - 6,
              child: _HomeMark(
                size: _markSize,
                selected: index == 2,
                onTap: () => onSelect(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.color,
    required this.activeColor,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final Color color;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? activeIcon : icon,
              size: 23,
              color: selected ? activeColor : color,
            ),
            const SizedBox(height: 5),
            // the selection is a dot, not a pill
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: selected ? 5 : 0,
              height: 5,
              decoration: BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The mark, sitting in the notch. Filled when home is the current page.
class _HomeMark extends StatelessWidget {
  const _HomeMark({
    required this.size,
    required this.selected,
    required this.onTap,
  });

  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkResponse(
        onTap: onTap,
        radius: size * 0.7,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: selected ? AppColors.brandGradient : null,
            color: selected ? null : Colors.white,
            border: selected
                ? null
                : Border.all(color: const Color(0xFFE9EDFB), width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1F1B2130),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          // his mark, knocked out to white when it sits on the brand fill
          child: selected
              ? ColorFiltered(
                  colorFilter:
                      const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                  child: AppLogo(size: size * 0.52),
                )
              : AppLogo(size: size * 0.52),
        ),
      ),
    );
  }
}

/// Rounded bar with a concave bite in the middle of its top edge.
class _NotchedBarPainter extends CustomPainter {
  const _NotchedBarPainter({
    required this.surface,
    required this.border,
    required this.notchRadius,
    required this.radius,
  });

  final Color surface;
  final Color border;
  final double notchRadius;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _path(size);
    // soft float
    canvas.drawShadow(path, const Color(0x3310162B), 12, true);
    canvas.drawPath(path, Paint()..color = surface);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  Path _path(Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final r = radius;
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(cx - notchRadius, 0)
      // the notch dips into the bar and comes back up
      ..arcToPoint(
        Offset(cx + notchRadius, 0),
        radius: Radius.circular(notchRadius),
        clockwise: false,
      )
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();
    return path;
  }

  @override
  bool shouldRepaint(_NotchedBarPainter old) =>
      old.surface != surface ||
      old.border != border ||
      old.notchRadius != notchRadius ||
      old.radius != radius;
}
