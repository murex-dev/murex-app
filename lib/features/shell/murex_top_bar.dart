import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';

/// The top half of the bar pair. It is the same object as the bottom bar: one
/// floating surface, the same 26 radius, the same hairline edge, the same
/// height, so the two read as a frame around the page rather than as a header
/// from one app and a nav bar from another.
class MurexTopBar extends StatelessWidget implements PreferredSizeWidget {
  const MurexTopBar({
    super.key,
    this.title,
    this.showMark = false,
    this.showWordmark = true,
    this.actions = const [],
    this.showBack = false,
    this.onBack,
    this.leading,
  });

  /// The screen's name. Ignored when [showMark] is true.
  final Widget? title;

  /// The app's own mark and wordmark, for the top of the main tabs.
  final bool showMark;

  /// The mark alone, for a bar that carries the brand without spending the
  /// width the wordmark needs.
  final bool showWordmark;

  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;

  /// Replaces the back control, for a screen that closes instead of going back.
  final Widget? leading;

  static const double barHeight = 62;
  static const double _sideMargin = 14;
  static const double _topMargin = 8;
  static const double _bottomMargin = 6;

  /// Room for the status bar. A preferred size cannot read the context, so
  /// the bar reserves the tallest status bar a phone has and pads to the real
  /// one inside build: the bar is never drawn under the clock, and it never
  /// overflows its own box.
  static const double _insetRoom = 48;

  @override
  Size get preferredSize => const Size.fromHeight(
      barHeight + _topMargin + _bottomMargin + _insetRoom);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF171C2C) : Colors.white;
    final line = isDark ? const Color(0xFF2A3147) : const Color(0xFFE9EDFB);
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);

    final inset = MediaQuery.viewPaddingOf(context).top;
    final top = inset > _insetRoom ? _insetRoom : inset;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _sideMargin,
        _topMargin + top,
        _sideMargin,
        _bottomMargin + (_insetRoom - top),
      ),
      child: Container(
        height: barHeight,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: line),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1B2130)
                  .withValues(alpha: isDark ? 0.3 : 0.05),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            if (leading != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: leading,
              )
            else if (showBack)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: IconButton(
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                  color: ink,
                  iconSize: 21,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            if (showMark)
              const Padding(
                padding: EdgeInsetsDirectional.only(start: 16, end: 8),
                child: AppLogo(size: 26),
              )
            else if (showBack)
              const SizedBox(width: 2)
            else
              const SizedBox(width: 18),
            if (showMark && showWordmark)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'MuRex',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                ),
              )
            else if (title != null)
              Flexible(
                child: DefaultTextStyle(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: ink,
                    fontFamily: 'Cairo',
                  ),
                  child: title!,
                ),
              ),
            const Spacer(),
            ...actions,
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// An icon in the top bar, drawn the way the bottom bar draws its items: a
/// quiet outline at rest, the brand colour when it is the active thing.
class MurexTopBarAction extends StatelessWidget {
  const MurexTopBarAction({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.filled = false,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool filled;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (filled) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(start: 4),
        child: IconButton.filled(
          style: IconButton.styleFrom(
            backgroundColor: AppColors.lightAccent,
            foregroundColor: Colors.white,
            minimumSize: const Size(38, 38),
          ),
          iconSize: 20,
          onPressed: onPressed,
          icon: Icon(icon),
          tooltip: tooltip,
        ),
      );
    }
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon),
      tooltip: tooltip,
      iconSize: 21,
      visualDensity: VisualDensity.compact,
      color: active
          ? AppColors.lightAccent
          : (isDark ? const Color(0xFF9AA3BC) : const Color(0xFF9AA2B5)),
    );
  }
}
