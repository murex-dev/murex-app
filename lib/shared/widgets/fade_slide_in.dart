import 'package:flutter/material.dart';

/// Motion with a job: a card that arrives when a list loads. Short, cheap,
/// no blur and nothing that repaints after it settles, so it holds up on an
/// ordinary Android phone.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;

  /// Position in the list, used for a small stagger that stops at six items so
  /// a long list never waits on animation.
  final int index;

  @override
  Widget build(BuildContext context) {
    final ms = 200 + index.clamp(0, 6) * 30;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
