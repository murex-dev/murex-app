import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The primary action of a screen: a brand-gradient pill that goes quiet when
/// disabled and shows its own spinner while busy, so call sites pass plain
/// text and a flag instead of building their own progress states.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.busy = false,
    this.height = 48,
    this.expand = true,
    this.pill = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool busy;
  final double height;
  final bool expand;

  /// A full pill: the auth family's action shape.
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onPressed != null && !busy;
    final radius = BorderRadius.circular(pill ? height / 2 : 14);

    final content = busy
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          )
        : DefaultTextStyle.merge(
            style: theme.textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
            child: IconTheme.merge(
              data: const IconThemeData(color: Colors.white, size: 20),
              child: child,
            ),
          );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: height,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled || busy ? 1 : 0.55,
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: Ink(
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: radius,
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color: AppColors.brandViolet.withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: enabled ? onPressed : null,
              child: Center(child: content),
            ),
          ),
        ),
      ),
    );
  }
}
