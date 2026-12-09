import 'package:flutter/material.dart';

/// The verification mark: one shape everywhere it appears, so a badge on a
/// card and a badge on a profile read as the same fact.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.label = true, this.compact = false});

  /// Whether the word rides along with the mark. On a tight row the mark
  /// alone still carries it, with the word as its tooltip.
  final bool label;
  final bool compact;

  static const Color _blue = Color(0xFF1D9BF0);

  @override
  Widget build(BuildContext context) {
    final mark = Icon(
      Icons.verified_rounded,
      size: compact ? 14 : 16,
      color: _blue,
    );
    if (!label) {
      return Tooltip(message: 'موثّق', child: mark);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 3),
        const Text(
          'موثّق',
          maxLines: 1,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: _blue,
          ),
        ),
      ],
    );
  }
}
