import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../habits/goal.dart';
import '../habits/habit_hue.dart';
import '../habits/habit_words.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';

/// A goal: how far along, whether that keeps its pace, and how long is left.
/// One counted by hand has a + of its own.
class GoalCard extends StatelessWidget {
  final Goal goal;
  final HabitHue hue;

  /// Epoch day.
  final int today;
  final VoidCallback? onOpen;
  final VoidCallback? onAdd;

  const GoalCard({
    super.key,
    required this.goal,
    required this.hue,
    required this.today,
    this.onOpen,
    this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = goalWords(goal, today);
    final steps = goal.milestones;
    final progress = goal.tracking == GoalTracking.metric || steps.isEmpty
        ? goal.progress
        : steps.where((m) => m.isDone).length / steps.length;
    final add = onAdd;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(AppRadius.panel),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                button: onOpen != null,
                child: InkWell(
                  onTap: onOpen,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      14,
                      add == null ? 16 : 8,
                      14,
                    ),
                    child: Row(
                      children: [
                        SweepRing(progress: progress, hue: hue),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                goal.title,
                                style: TextStyle(
                                  fontSize: AppType.t15,
                                  fontWeight: FontWeight.w500,
                                  color: c.fg,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(text: w.amount),
                                    if (w.pace.isNotEmpty) ...[
                                      const TextSpan(text: ' · '),
                                      TextSpan(
                                        text: w.pace,
                                        style: w.late
                                            ? TextStyle(color: c.warning)
                                            : null,
                                      ),
                                    ],
                                    if (w.left.isNotEmpty)
                                      TextSpan(text: ' · ${w.left}'),
                                  ],
                                ),
                                style: TextStyle(
                                  fontSize: AppType.t12,
                                  color: c.muted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (add != null)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: IconButton.outlined(
                tooltip: 'Add ${grouped(goal.step)} to ${goal.title}',
                onPressed: add,
                icon: const Icon(Icons.add_rounded, size: 20),
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(44),
                  foregroundColor: c.fg,
                  side: BorderSide(color: c.border),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Progress as one stroke that brightens towards its tip.
class SweepRing extends StatelessWidget {
  final double progress;
  final HabitHue hue;
  final double size;

  const SweepRing({
    super.key,
    required this.progress,
    required this.hue,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = Theme.of(context).brightness;
    final dark = b == Brightness.dark;
    // Teal sinks into a dark card, so its ring is a step brighter there.
    final lift = dark && hue == HabitHue.teal;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
      duration: AppMotion.duration(
        context,
        AppMotion.settle(AppMotion.slowSpatial),
      ),
      curve: AppMotion.curve(AppMotion.slowSpatial),
      builder: (context, v, _) => CustomPaint(
        size: Size.square(size),
        painter: _SweepPainter(
          v.clamp(0.0, 1.0),
          lift ? const Color(0xFF35A994) : hue.base(b),
          lift ? const Color(0xFF8AE8D4) : hue.light(b),
          // A tint behind the stroke turns muddy on dark.
          dark
              ? Color.lerp(c.surface, c.fg, 0.11)!
              : hue.base(b).withValues(alpha: 0.16),
        ),
      ),
    );
  }
}

class _SweepPainter extends CustomPainter {
  final double v;
  final Color from;
  final Color to;
  final Color track;

  const _SweepPainter(this.v, this.from, this.to, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 5.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, p..color = track);
    if (v <= 0) return;
    // The round cap reaches back past the start, so the sweep begins that
    // much earlier and the seam never shows inside it.
    final cap = stroke / rect.width;
    final sweep = math.pi * 2 * v;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-math.pi / 2 - cap);
    final centred = Rect.fromCircle(
      center: Offset.zero,
      radius: rect.width / 2,
    );
    canvas
      ..drawArc(
        centred,
        cap,
        sweep,
        false,
        p
          ..color = const Color(0xFF000000)
          ..shader = SweepGradient(
            colors: [from, to],
            stops: [
              cap / (math.pi * 2),
              math.min(1, (cap + sweep) / (math.pi * 2)),
            ],
          ).createShader(centred),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_SweepPainter old) =>
      old.v != v || old.from != from || old.to != to || old.track != track;
}
