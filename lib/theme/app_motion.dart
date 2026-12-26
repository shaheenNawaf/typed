import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Motion tokens for the whole app: four durations, three easings, and the
/// Material 3 Expressive springs (docs/VISUAL-IDENTITY.md, section 5).
///
/// Every animation should collapse to zero when the OS reduce-motion setting
/// is on — use [duration] instead of the raw tokens at call sites that have
/// a BuildContext.
class AppMotion {
  AppMotion._();

  /// Exits, hover states, pressed feedback.
  static const Duration fast = Duration(milliseconds: 120);

  /// Selection, hover lift, toggles.
  static const Duration base = Duration(milliseconds: 200);

  /// Panel reveal, view switch, sheets.
  static const Duration slow = Duration(milliseconds: 320);

  /// Mobile editor open/close, onboarding paging.
  static const Duration page = Duration(milliseconds: 450);

  /// Fast start, gentle landing — the default for pushes and reveals.
  static const Curve emphasized = Cubic(0.2, 0.0, 0.0, 1.0);

  /// For things coming in.
  static const Curve decelerate = Cubic(0.05, 0.7, 0.1, 1.0);

  /// For things going out.
  static const Curve accelerate = Cubic(0.3, 0.0, 0.8, 0.15);

  // ── springs: a damping ratio and a stiffness, not a duration ──

  /// Presses, ticks, swipe release, the + menu. Visible bounce.
  static final SpringDescription fastSpatial =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 800, ratio: 0.6);

  /// Rows making room, the voice sheet growing out of +.
  static final SpringDescription defaultSpatial =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 380, ratio: 0.8);

  /// Rings and progress filling.
  static final SpringDescription slowSpatial =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 200, ratio: 0.8);

  /// Heights collapsing, sheets closing: quick, no visible bounce.
  static final SpringDescription standardFastSpatial =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 1400, ratio: 0.9);

  /// The dot's own body, when it lands (lib/widgets/the_dot.dart). Nothing
  /// else in the app wobbles this much.
  static final SpringDescription jelly =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 620, ratio: 0.32);

  /// Colour, opacity, the strike line. Never bounces; pair with
  /// [effectsDuration].
  static const Curve effects = Cubic(0.23, 1, 0.32, 1);
  static const Duration effectsDuration = Duration(milliseconds: 200);

  /// [spring] as a Curve, for implicit widgets (AnimatedScale and friends)
  /// that take a duration and a curve. Pair it with [settle] of the same
  /// spring, so the curve ends when the spring comes to rest.
  static Curve curve(SpringDescription spring) =>
      _curves.putIfAbsent(spring, () => SpringCurve(spring));
  static final _curves = <SpringDescription, SpringCurve>{};

  /// How long [spring] takes to come to rest from 0 to 1.
  static Duration settle(SpringDescription spring) => _settles.putIfAbsent(
    spring,
    () => Duration(
      microseconds: (SpringCurve.settleSeconds(spring) * 1e6).round(),
    ),
  );
  static final _settles = <SpringDescription, Duration>{};

  /// [base] (or any duration) collapsed to zero when the OS asks for
  /// reduced motion.
  static Duration duration(BuildContext context, Duration base) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;
}

/// A spring from 0 to 1 at rest, stretched over its own settling time.
class SpringCurve extends Curve {
  SpringCurve(SpringDescription spring)
    : _sim = SpringSimulation(spring, 0, 1, 0),
      _seconds = settleSeconds(spring);

  final SpringSimulation _sim;
  final double _seconds;

  @override
  double transformInternal(double t) => _sim.x(t * _seconds);

  /// The last moment the spring is more than 0.2 % away from 1.
  static double settleSeconds(SpringDescription spring) {
    final sim = SpringSimulation(spring, 0, 1, 0);
    var last = 0.0;
    for (var t = 0.0; t < 3; t += 0.002) {
      if ((sim.x(t) - 1).abs() > 0.002) last = t;
    }
    return last + 0.002;
  }
}
