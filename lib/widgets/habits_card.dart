import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../habits/habit.dart';
import '../habits/habit_dates.dart';
import '../habits/habit_words.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/task_icon.dart';
import 'swipe_row.dart';

/// The Habits card on the Tasks tab: the same card as a list, one row per
/// habit. The ring is this week's plan and is also the tick; the dots are
/// the week day by day.
class HabitsCard extends StatelessWidget {
  final List<Habit> habits;

  /// Epoch day.
  final int today;

  /// The ring was tapped: one more, or done, or not done after all.
  final ValueChanged<Habit> onTick;

  /// Swiped right: done for today, whatever was left of it.
  final ValueChanged<Habit> onDone;
  final ValueChanged<Habit> onOpen;
  final VoidCallback onNew;

  /// "Habits" itself: all of them, looked back on.
  final VoidCallback onLookBack;

  const HabitsCard({
    super.key,
    required this.habits,
    required this.today,
    required this.onTick,
    required this.onDone,
    required this.onOpen,
    required this.onNew,
    required this.onLookBack,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final left = habitsLeft(habits, today);
    final anyDone = habits.any((h) => h.isDoneOn(today));
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: c.border.withValues(alpha: 0.8)),
      ),
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (habits.isNotEmpty) ...[
            Semantics(
              button: true,
              hint: 'Look back on all of them',
              child: InkWell(
                onTap: onLookBack,
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
                    child: Row(
                      children: [
                        Text(
                          'Habits',
                          style: TextStyle(
                            fontSize: AppType.t15,
                            fontWeight: FontWeight.w600,
                            color: c.fg,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: c.muted,
                        ),
                        const SizedBox(width: 8),
                        if (left > 0 || anyDone)
                          Expanded(
                            child: Text(
                              left > 0 ? '$left left today' : 'Done for today',
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: AppType.t12,
                                color: c.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _WeekLetters(today: today),
            for (final h in habits)
              SwipeRow(
                key: ValueKey('habit-${h.id}'),
                start: h.isDoneOn(today)
                    ? null
                    : SwipeAction(
                        icon: Icons.check_rounded,
                        label: 'Done',
                        color: c.accent,
                        onCommit: () => onDone(h),
                      ),
                child: _HabitRow(
                  habit: h,
                  today: today,
                  onTick: () => onTick(h),
                  onOpen: () => onOpen(h),
                ),
              ),
          ],
          InkWell(
            onTap: onNew,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Icon(Icons.add_rounded, size: 22, color: c.muted),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'New habit',
                      style: TextStyle(fontSize: AppType.t15, color: c.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const double _cell = 15;

/// M T W T F S S over the dots, today's letter in ink.
class _WeekLetters extends StatelessWidget {
  final int today;

  const _WeekLetters({required this.today});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final start = WeekStart.ofEpoch(today);
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (var day = start; day < start + 7; day++)
              SizedBox(
                width: _cell,
                child: Text(
                  const [
                    'M',
                    'T',
                    'W',
                    'T',
                    'F',
                    'S',
                    'S',
                  ][dateOfEpochDay(day).weekday - 1],
                  textAlign: TextAlign.center,
                  // A column as wide as its dot: it can't grow with the text.
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: AppType.t10,
                    fontWeight: FontWeight.w600,
                    color: day == today ? c.fg : c.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  final Habit habit;
  final int today;
  final VoidCallback onTick;
  final VoidCallback onOpen;

  const _HabitRow({
    required this.habit,
    required this.today,
    required this.onTick,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final meta = habitMeta(habit, today);
    final done = habit.isDoneOn(today);
    return Row(
      children: [
        HabitRing(habit: habit, today: today, onTap: onTick),
        const SizedBox(width: 4),
        Expanded(
          child: Semantics(
            button: true,
            label: '${habit.name}, $meta${done ? ', done today' : ''}',
            excludeSemantics: true,
            onTap: onOpen,
            child: InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            habit.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppType.t15,
                              fontWeight: FontWeight.w500,
                              color: c.fg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                    const SizedBox(width: 8),
                    for (final m in weekMarks(habit, today))
                      SizedBox(
                        width: _cell,
                        child: Center(child: _Dot(m)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  final HabitMark mark;

  const _Dot(this.mark);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (double size, Color? fill, Color? line) = switch (mark) {
      HabitMark.done => (10, c.accent, null),
      HabitMark.repaired => (10, Color.lerp(c.surface, c.accent, 0.45), null),
      HabitMark.open => (10, null, c.accent),
      HabitMark.missed => (10, null, c.muted.withValues(alpha: 0.6)),
      HabitMark.rest => (4, c.muted.withValues(alpha: 0.5), null),
      HabitMark.future => (6, c.border, null),
    };
    return AnimatedContainer(
      duration: AppMotion.duration(context, AppMotion.effectsDuration),
      curve: AppMotion.effects,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill ?? c.accent.withValues(alpha: 0),
        border: line == null ? null : Border.all(color: line, width: 1.8),
      ),
    );
  }
}

/// A habit's icon inside its week: the ring fills as the week's days are
/// done, and the disc lights when today is. Tapping it ticks; with no
/// [onTap] it only shows.
class HabitRing extends StatefulWidget {
  final Habit habit;
  final int today;
  final VoidCallback? onTap;

  /// The disc's width.
  final double size;

  /// Under the icon while today is open, where the ring covers something
  /// (Home's spine).
  final Color? fill;

  const HabitRing({
    super.key,
    required this.habit,
    required this.today,
    this.onTap,
    this.size = 36,
    this.fill,
  });

  @override
  State<HabitRing> createState() => _HabitRingState();
}

class _HabitRingState extends State<HabitRing>
    with SingleTickerProviderStateMixin {
  // Unbounded: the spring overshoots past 1 on its way back.
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  /// Squeeze in 90 ms, then spring back (docs/VISUAL-IDENTITY.md, "Tick").
  Future<void> _pop() async {
    await _scale.animateTo(
      0.86,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    _scale.animateWith(SpringSimulation(AppMotion.fastSpatial, 0.86, 1, 0));
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = widget.habit;
    final done = h.isDoneOn(widget.today);
    final counted = h.isCounted && !done;
    final size = widget.size;
    final disc = ScaleTransition(
      scale: _scale,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: weekProgress(h, widget.today)),
        duration: AppMotion.duration(
          context,
          AppMotion.settle(AppMotion.slowSpatial),
        ),
        curve: AppMotion.curve(AppMotion.slowSpatial),
        builder: (context, v, icon) => CustomPaint(
          foregroundPainter: _RingPainter(
            progress: done ? 1 : v.clamp(0.0, 1.0),
            track: c.border,
            color: c.accent,
          ),
          child: icon,
        ),
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.effectsDuration),
          curve: AppMotion.effects,
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done
                ? c.accent
                : widget.fill ?? c.accent.withValues(alpha: 0),
          ),
          child: Center(
            child: HabitGlyph(
              habit: h,
              size: size / 2,
              color: done ? c.onAccent : c.fg,
            ),
          ),
        ),
      ),
    );
    final onTap = widget.onTap;
    if (onTap == null) return ExcludeSemantics(child: disc);
    return Semantics(
      button: true,
      checked: done,
      label: counted
          ? 'Add one to ${h.name}, ${h.amountOn(widget.today)} of ${h.goal}'
          : h.name,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        radius: 26,
        onTap: () {
          done ? HapticFeedback.selectionClick() : HapticFeedback.lightImpact();
          if (!MediaQuery.disableAnimationsOf(context)) _pop();
          onTap();
        },
        child: SizedBox(
          width: 52,
          height: 52,
          child: Center(child: disc),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color track;
  final Color color;

  const _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, p..color = track);
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      p..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.track != track || old.color != color;
}

/// The habit's emoji when it has one (Trackd let people pick), otherwise an
/// icon read off its name.
class HabitGlyph extends StatelessWidget {
  final Habit habit;
  final double size;
  final Color color;

  const HabitGlyph({
    super.key,
    required this.habit,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final icon = habit.icon;
    final emoji = icon.isNotEmpty && icon.runes.every((r) => r > 127);
    return emoji
        ? Text(
            icon,
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontSize: size * 0.85, height: 1),
          )
        : Icon(habitIcon(habit.name), size: size, color: color);
  }
}
