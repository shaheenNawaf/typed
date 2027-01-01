import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The five colours that tell habits and goals apart, in the order they are
/// handed out. Each is two shades: a block is lit from [light] to [base], so
/// it never reads as flat paint (docs/VISUAL-IDENTITY.md, section 4).
///
/// The set was checked pair by pair for colour-blind readers. They still
/// always sit beside an icon or a name, never alone.
enum HabitHue {
  violet(
    (Color(0xFFB79CFF), Color(0xFF6C5CF2), Color(0xFF9485F8)),
    (Color(0xFF9C86FF), Color(0xFF5B4BE0), Color(0xFF5F4FE6)),
  ),
  tomato(
    (Color(0xFFFF8F6E), Color(0xFFF4623E), Color(0xFFF8744F)),
    (Color(0xFFFF8A68), Color(0xFFE4532F), Color(0xFFE2502C)),
  ),
  sky(
    (Color(0xFFA9E4FF), Color(0xFF56B4F5), Color(0xFF6CC0F7)),
    (Color(0xFF74C6FA), Color(0xFF2E93DC), Color(0xFF2487CF)),
  ),
  lime(
    (Color(0xFFE2F7A4), Color(0xFFB4DC5A), Color(0xFFBCE06A)),
    (Color(0xFFC2E45C), Color(0xFF8FBF22), Color(0xFF6F9A0E)),
  ),
  teal(
    (Color(0xFF6FC7B4), Color(0xFF2C8F7F), Color(0xFF45A896)),
    (Color(0xFF4FB3A0), Color(0xFF1E7A6C), Color(0xFF1E7A6C)),
  );

  const HabitHue(this._dark, this._light);

  final (Color, Color, Color) _dark;
  final (Color, Color, Color) _light;

  (Color, Color, Color) _of(Brightness b) =>
      b == Brightness.dark ? _dark : _light;

  Color light(Brightness b) => _of(b).$1;
  Color base(Brightness b) => _of(b).$2;

  /// One flat shade, for icons.
  Color ink(Brightness b) => _of(b).$3;

  /// A lit block: light at the top left, deep at the bottom right.
  /// [strength] below 1 fades it into [ground].
  LinearGradient lit(Brightness b, {double strength = 1, Color? ground}) =>
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        transform: const _Lean(),
        stops: const [0, 0.78],
        colors: [
          for (final color in [light(b), base(b)])
            ground == null ? color : Color.lerp(ground, color, strength)!,
        ],
      );

  static HabitHue? byName(String name) {
    for (final h in values) {
      if (h.name == name) return h;
    }
    return null;
  }

  /// The colour used least so far; the earlier one on a tie.
  static HabitHue next(Iterable<String> used) {
    final counts = {for (final h in values) h: 0};
    for (final name in used) {
      final h = byName(name);
      if (h != null) counts[h] = counts[h]! + 1;
    }
    return values.reduce((a, b) => counts[b]! < counts[a]! ? b : a);
  }
}

/// Light falling from the top, leaning 20 degrees, whatever the block's shape.
/// Alignments alone would turn it sideways on a wide, short block.
class _Lean extends GradientTransform {
  const _Lean();

  static const _angle = 20 * math.pi / 180;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    if (bounds.isEmpty) return null;
    // Long enough to reach from corner to corner.
    final reach =
        (bounds.width * math.sin(_angle) + bounds.height * math.cos(_angle)) /
        bounds.height;
    final at = bounds.center;
    return Matrix4.translationValues(at.dx, at.dy, 0)
      ..multiply(Matrix4.rotationZ(-_angle))
      ..multiply(Matrix4.diagonal3Values(reach, reach, 1))
      ..multiply(Matrix4.translationValues(-at.dx, -at.dy, 0));
  }
}
