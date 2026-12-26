import 'package:flutter/material.dart';

/// [AnimatedSize] that steps aside when the OS asks for reduced motion.
/// Giving AnimatedSize a zero duration instead makes it finish inside its
/// own layout, which Flutter rejects.
class EaseSize extends StatelessWidget {
  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;
  final Widget child;

  const EaseSize({
    super.key,
    required this.duration,
    this.curve = Curves.linear,
    this.alignment = Alignment.center,
    required this.child,
  });

  @override
  Widget build(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: duration,
          curve: curve,
          alignment: alignment,
          child: child,
        );
}
