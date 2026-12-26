import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';

/// What a swipe in one direction does.
class SwipeAction {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onCommit;

  const SwipeAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onCommit,
  });
}

/// The one swipe feel for every list row (docs/VISUAL-IDENTITY.md, "Swipe").
///
/// The row follows the finger 1:1 and resists past [_resist]. It arms at
/// [_arm] px or on a flick faster than [_flick] px/s, with a selection click
/// when it arms. Released, it carries the finger's speed into a fast-spatial
/// spring: off the edge to commit, or back home. A row in flight can be
/// grabbed again.
///
/// [start] is a swipe to the right (tasks: Done), [end] to the left (tasks:
/// Tomorrow). Either can be null.
class SwipeRow extends StatefulWidget {
  final Widget child;
  final SwipeAction? start;
  final SwipeAction? end;

  const SwipeRow({super.key, required this.child, this.start, this.end});

  @override
  State<SwipeRow> createState() => _SwipeRowState();
}

const double _arm = 80;
const double _resist = 140;
const double _flick = 600;

class _SwipeRowState extends State<SwipeRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _x;
  double _drag = 0; // the finger's travel, before resistance
  bool _armed = false;

  @override
  void initState() {
    super.initState();
    _x = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  bool get _reduce => MediaQuery.disableAnimationsOf(context);

  /// Finger travel to row offset: 1:1, then a third as much past [_resist].
  double _resisted(double d) {
    final a = d.abs();
    final r = a <= _resist ? a : _resist + (a - _resist) / 3;
    return d.sign * r;
  }

  void _onStart(DragStartDetails _) {
    _x.stop();
    // Grabbed mid-flight: carry on from where the row is.
    _drag = _x.value;
  }

  void _onUpdate(DragUpdateDetails d) {
    var next = _drag + d.primaryDelta!;
    if (widget.start == null && next > 0) next = 0;
    if (widget.end == null && next < 0) next = 0;
    _drag = next;
    _x.value = _resisted(_drag);
    final armed = _x.value.abs() >= _arm;
    if (armed != _armed) {
      setState(() => _armed = armed);
      if (armed) HapticFeedback.selectionClick();
    }
  }

  Future<void> _onEnd(DragEndDetails d) async {
    final v = d.primaryVelocity ?? 0;
    final x = _x.value;
    final flickRight = v > _flick && widget.start != null;
    final flickLeft = v < -_flick && widget.end != null;
    final commitRight = x > 0 && (_armed || flickRight) && v > -_flick;
    final commitLeft = x < 0 && (_armed || flickLeft) && v < _flick;
    final action = commitRight || (x == 0 && flickRight)
        ? widget.start
        : commitLeft || (x == 0 && flickLeft)
        ? widget.end
        : null;
    _drag = 0;
    if (action == null) {
      _home(v);
      return;
    }
    final dir = action == widget.start ? 1.0 : -1.0;
    final width = context.size?.width ?? 400;
    if (_reduce) {
      _x.value = 0;
    } else {
      // Off the edge with the finger's speed; the row is gone well before
      // the spring settles, so stop at the edge.
      final sim = SpringSimulation(
        AppMotion.fastSpatial,
        x,
        dir * (width + 40),
        v,
      );
      // Done the moment the row clears the edge, not when the spring has
      // finished settling out of sight.
      var cleared = false;
      void edge() {
        if (!cleared && _x.value.abs() >= width) {
          cleared = true;
          _x.stop();
        }
      }

      _x.addListener(edge);
      try {
        await _x.animateWith(sim).orCancel;
      } on TickerCanceled {
        // Stopped at the edge, or grabbed again mid-flight (then the new
        // drag decides).
        if (!cleared) {
          _x.removeListener(edge);
          return;
        }
      }
      _x.removeListener(edge);
      if (!mounted) return;
    }
    action.onCommit();
    if (!mounted) return;
    // A row that stays (moved to tomorrow, an undone tick) comes home.
    setState(() => _armed = false);
    _x.value = 0;
  }

  void _home(double v) {
    setState(() => _armed = false);
    if (_reduce) {
      _x.value = 0;
      return;
    }
    _x.animateWith(SpringSimulation(AppMotion.fastSpatial, _x.value, 0, v));
  }

  @override
  Widget build(BuildContext context) {
    // The same tree with or without actions, so a row that stops being
    // swipeable (a ticked task) keeps its state and animates in place.
    final active = widget.start != null || widget.end != null;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // The row's own buttons (the check, a tap to open) carry the actions
      // for screen readers; a drag's scroll actions only confused them.
      excludeFromSemantics: true,
      onHorizontalDragStart: active ? _onStart : null,
      onHorizontalDragUpdate: active ? _onUpdate : null,
      onHorizontalDragEnd: active ? _onEnd : null,
      child: AnimatedBuilder(
        animation: _x,
        child: widget.child,
        builder: (context, child) {
          final x = _x.value;
          final action = x > 0 ? widget.start : widget.end;
          final reveal = (x.abs() / _arm).clamp(0.0, 1.0);
          // The colour fills only the gap the row leaves; rows are often
          // see-through, so a full-width layer would show under the text.
          return ClipRect(
            child: Stack(
              children: [
                if (action != null && x != 0)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: x > 0 ? 0 : null,
                    right: x < 0 ? 0 : null,
                    width: x.abs(),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      child: _Behind(
                        action: action,
                        onRight: x < 0,
                        reveal: reveal,
                        armed: _armed,
                      ),
                    ),
                  ),
                Transform.translate(offset: Offset(x, 0), child: child),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The colour, icon and word revealed behind a row as it moves.
class _Behind extends StatelessWidget {
  final SwipeAction action;
  final bool onRight;
  final double reveal;
  final bool armed;

  const _Behind({
    required this.action,
    required this.onRight,
    required this.reveal,
    required this.armed,
  });

  @override
  Widget build(BuildContext context) {
    final color = action.color;
    final fill = Color.lerp(
      color.withValues(alpha: 0.10),
      color.withValues(alpha: 0.22),
      armed ? 1 : 0,
    )!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      // The gap starts narrow: the label keeps its size and is clipped
      // rather than squeezed.
      child: OverflowBox(
        maxWidth: double.infinity,
        alignment: onRight ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Opacity(
            opacity: reveal,
            child: AnimatedScale(
              scale: armed ? 1 : 0.9,
              duration: AppMotion.settle(AppMotion.fastSpatial),
              curve: AppMotion.curve(AppMotion.fastSpatial),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(action.icon, size: 20, color: color),
                  const SizedBox(width: 6),
                  Text(
                    action.label,
                    style: TextStyle(
                      fontSize: AppType.t13_5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
