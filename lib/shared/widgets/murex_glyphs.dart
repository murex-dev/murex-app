import 'package:flutter/material.dart';

/// MuRex's own action glyphs. The stock heart, speech bubble and share arrow
/// are the reason a post card reads as 2015 Material, so the three actions are
/// drawn here instead: an angular heart, a reply bracket, and an outbound
/// arrow leaving a tray. Each one has a real filled state.
class MurexGlyph extends StatelessWidget {
  const MurexGlyph.like({
    super.key,
    required this.color,
    this.filled = false,
    this.size = 20,
  })  : _kind = _GlyphKind.like,
        _stroke = filled ? 0 : 1.7;

  const MurexGlyph.comment({
    super.key,
    required this.color,
    this.filled = false,
    this.size = 20,
  })  : _kind = _GlyphKind.comment,
        _stroke = filled ? 0 : 1.7;

  const MurexGlyph.share({
    super.key,
    required this.color,
    this.filled = false,
    this.size = 20,
  })  : _kind = _GlyphKind.share,
        _stroke = filled ? 0 : 1.7;

  final Color color;
  final bool filled;
  final double size;
  final _GlyphKind _kind;
  final double _stroke;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GlyphPainter(kind: _kind, color: color, stroke: _stroke),
      ),
    );
  }
}

enum _GlyphKind { like, comment, share }

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter({
    required this.kind,
    required this.color,
    required this.stroke,
  });

  final _GlyphKind kind;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case _GlyphKind.like:
        // Angular heart: two shoulders, a notch, a sharp point.
        final path = Path()
          ..moveTo(w * 0.5, h * 0.88)
          ..lineTo(w * 0.12, h * 0.52)
          ..cubicTo(w * 0.02, h * 0.38, w * 0.08, h * 0.16, w * 0.28, h * 0.16)
          ..cubicTo(w * 0.40, h * 0.16, w * 0.46, h * 0.24, w * 0.5, h * 0.30)
          ..cubicTo(w * 0.54, h * 0.24, w * 0.60, h * 0.16, w * 0.72, h * 0.16)
          ..cubicTo(w * 0.92, h * 0.16, w * 0.98, h * 0.38, w * 0.88, h * 0.52)
          ..close();
        if (stroke == 0) {
          canvas.drawPath(path, fill);
        } else {
          canvas.drawPath(path, line);
        }
        break;
      case _GlyphKind.comment:
        // A reply bracket with one line of content inside.
        final rect = RRect.fromLTRBR(
          w * 0.10,
          h * 0.14,
          w * 0.90,
          h * 0.70,
          Radius.circular(w * 0.22),
        );
        final tail = Path()
          ..moveTo(w * 0.32, h * 0.68)
          ..lineTo(w * 0.28, h * 0.90)
          ..lineTo(w * 0.52, h * 0.68)
          ..close();
        if (stroke == 0) {
          canvas.drawRRect(rect, fill);
          canvas.drawPath(tail, fill);
        } else {
          canvas.drawRRect(rect, line);
          canvas.drawPath(tail, line);
          canvas.drawLine(
            Offset(w * 0.30, h * 0.42),
            Offset(w * 0.70, h * 0.42),
            line..strokeWidth = stroke * 0.85,
          );
        }
        break;
      case _GlyphKind.share:
        // An arrow leaving a tray: outbound, not the stock share square.
        final tray = Path()
          ..moveTo(w * 0.20, h * 0.52)
          ..lineTo(w * 0.20, h * 0.86)
          ..lineTo(w * 0.80, h * 0.86)
          ..lineTo(w * 0.80, h * 0.52);
        canvas.drawPath(tray, line);
        final arrow = Path()
          ..moveTo(w * 0.50, h * 0.66)
          ..lineTo(w * 0.50, h * 0.14);
        canvas.drawPath(arrow, line);
        final head = Path()
          ..moveTo(w * 0.32, h * 0.30)
          ..lineTo(w * 0.50, h * 0.12)
          ..lineTo(w * 0.68, h * 0.30);
        canvas.drawPath(head, line);
        break;
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.color != color ||
      oldDelegate.stroke != stroke;
}
