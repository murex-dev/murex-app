import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// One shimmering placeholder block. The gradient sweeps across on a loop, so
/// a loading screen looks alive instead of frozen (spec §7 asks for a
/// skeleton, the motion is what makes it read as "loading").
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? const Color(0xFF1B2136) : const Color(0xFFEDF1F9);
    final highlight =
        isDark ? const Color(0xFF232A44) : const Color(0xFFF8FAFF);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius:
                widget.circle ? null : BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              colors: [base, highlight, base],
              stops: const [0.0, 0.5, 1.0],
              begin: Alignment(-1.8 + 3.6 * t, 0),
              end: Alignment(-0.8 + 3.6 * t, 0),
            ),
          ),
        );
      },
    );
  }
}

/// Rotating brand ring, used around avatars that have something new.
class GradientRing extends StatefulWidget {
  const GradientRing({
    super.key,
    required this.child,
    this.size = 62,
    this.thickness = 2.5,
    this.spin = true,
  });

  final Widget child;
  final double size;
  final double thickness;
  final bool spin;

  @override
  State<GradientRing> createState() => _GradientRingState();
}

class _GradientRingState extends State<GradientRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void initState() {
    super.initState();
    if (widget.spin) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inner = widget.size - widget.thickness * 2 - 4;
    final ring = Container(
      width: widget.size,
      height: widget.size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.brandSweep,
      ),
    );
    final spinning = widget.spin
        ? AnimatedBuilder(
            animation: _controller,
            builder: (context, child) => Transform.rotate(
                angle: _controller.value * 6.283, child: child),
            child: ring,
          )
        : ring;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          spinning,
          Container(
            width: inner + 4,
            height: inner + 4,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: inner, height: inner, child: widget.child),
        ],
      ),
    );
  }
}
