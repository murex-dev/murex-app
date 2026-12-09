import 'package:flutter/material.dart';

/// The chevron that means "this opens forward", in the current reading
/// direction.
///
/// It is drawn instead of taken from the icon font on purpose. The Material
/// chevrons and the `arrow_*_ios` glyphs carry `matchTextDirection: true`, so
/// inside a right-to-left screen they mirror themselves: an icon asked to
/// point forward in Arabic ends up pointing back, and it looks correct to
/// anyone reading the source. Painting the two strokes here removes that
/// second flip, and the widget reads the direction from the widget tree, so
/// every screen that uses it points the same way.
class ForwardChevron extends StatelessWidget {
  const ForwardChevron({super.key, required this.color, this.size = 12});

  final Color color;

  /// Height of the glyph. The width follows it.
  final double size;

  @override
  Widget build(BuildContext context) {
    final forwardLeft = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      width: size * 0.6,
      height: size,
      child: CustomPaint(
        painter: _ForwardChevronPainter(
          color: color,
          forwardLeft: forwardLeft,
          stroke: size * 0.16,
        ),
      ),
    );
  }
}

class _ForwardChevronPainter extends CustomPainter {
  _ForwardChevronPainter({
    required this.color,
    required this.forwardLeft,
    required this.stroke,
  });

  final Color color;
  final bool forwardLeft;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final inset = stroke / 2;
    final w = size.width;
    final h = size.height;
    final path = Path();
    if (forwardLeft) {
      path.moveTo(w - inset, inset);
      path.lineTo(inset, h / 2);
      path.lineTo(w - inset, h - inset);
    } else {
      path.moveTo(inset, inset);
      path.lineTo(w - inset, h / 2);
      path.lineTo(inset, h - inset);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ForwardChevronPainter old) =>
      old.color != color ||
      old.forwardLeft != forwardLeft ||
      old.stroke != stroke;
}
