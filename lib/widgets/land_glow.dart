import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';

/// What was just added (by the voice sheet), so the rows it lands as can
/// glow once (docs/VISUAL-IDENTITY.md, "Voice sheet"). Keys are task texts
/// or money entry ids; each glows at most once, and only for a few seconds
/// after it was marked.
class Landed {
  Landed._();

  static const window = Duration(seconds: 4);
  static final _at = <String, DateTime>{};

  static String _norm(String key) => key.trim().toLowerCase();

  static void mark(Iterable<String> keys) {
    final now = DateTime.now();
    for (final k in keys) {
      if (k.trim().isNotEmpty) _at[_norm(k)] = now;
    }
  }

  /// True once for a key marked within [window]; the glow is spent after.
  static bool take(String key) {
    final at = _at.remove(_norm(key));
    return at != null && DateTime.now().difference(at) <= window;
  }

  @visibleForTesting
  static void clear() => _at.clear();
}

/// Glows [child] in the accent and fades it out when [landedKey] was just
/// added; otherwise just [child].
class LandGlow extends StatefulWidget {
  final String landedKey;
  final Widget child;

  const LandGlow({super.key, required this.landedKey, required this.child});

  @override
  State<LandGlow> createState() => _LandGlowState();
}

class _LandGlowState extends State<LandGlow>
    with SingleTickerProviderStateMixin {
  AnimationController? _fade;

  @override
  void initState() {
    super.initState();
    if (Landed.take(widget.landedKey)) {
      _fade = AnimationController(
        vsync: this,
        value: 1,
        duration: const Duration(milliseconds: 1600),
      );
      // Hold the glow while the sheet finishes closing, then let it go.
      Future.delayed(const Duration(milliseconds: 350), () {
        if (mounted) _fade?.animateTo(0, curve: AppMotion.effects);
      });
    }
  }

  @override
  void dispose() {
    _fade?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = _fade;
    if (fade == null) return widget.child;
    final c = context.colors;
    return AnimatedBuilder(
      animation: fade,
      child: widget.child,
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: c.accent.withValues(alpha: 0.16 * fade.value),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: child,
      ),
    );
  }
}
