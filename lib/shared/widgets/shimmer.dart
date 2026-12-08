import 'package:flutter/material.dart';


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
/// Kept for every call site that used to draw a brand ring around an avatar.
/// Abdo asked for the rings gone, so this now just reserves the same square
/// and hands back the avatar itself; nothing else at the call sites changes.
class GradientRing extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return SizedBox(width: size, height: size, child: child);
  }
}
