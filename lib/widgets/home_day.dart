import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../habits/habit.dart';
import '../habits/habit_dates.dart';
import '../habits/habit_words.dart';
import '../home/spent_today.dart';
import '../home/today_plan.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/cutoff.dart';
import '../utils/date_format.dart';
import '../utils/finance_utils.dart';
import '../utils/markdown_display.dart' show ChecklistItem;
import '../utils/task_dates.dart' show clockRange, stripTaskDate;
import '../voice/when_parser.dart' show SpokenWhen;
import '../utils/task_icon.dart';
import 'home_modules.dart' show dueLabel;
import 'ease_size.dart';
import 'habits_card.dart' show HabitRing;
import 'land_glow.dart';
import 'swipe_row.dart';
import 'task_row.dart';

// The locked Home (docs/VISUAL-IDENTITY.md, section 7): the day's title, the
// money line, the now line, the Up next card, and the day in four sections
// that tidy themselves. Nothing here needs a tap just to stay readable.

const _fallback = ['Roboto', 'Noto Sans', 'sans-serif'];

// ── title ──────────────────────────────────────────────────────────────────

/// "Thursday", with "DECEMBER" quietly on the right and, with
/// [onToggleWeek], the ⋯ key that folds the week strip away.
class HomeDayTitle extends StatelessWidget {
  final DateTime now;
  final bool weekOpen;
  final VoidCallback? onToggleWeek;

  const HomeDayTitle({
    super.key,
    required this.now,
    this.weekOpen = true,
    this.onToggleWeek,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                monthName(now.month),
                style: TextStyle(
                  fontSize: AppType.t28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  height: 1.15,
                  color: c.fg,
                ),
              ),
            ),
          ),
          if (!weekOpen)
            Text(
              '${weekdayName(now.weekday).substring(0, 3)} ${now.day}'
                  .toUpperCase(),
              style: TextStyle(
                fontSize: AppType.t11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.9,
                color: c.muted,
              ),
            ),
          if (onToggleWeek != null) ...[
            const SizedBox(width: 12),
            _WeekKey(open: weekOpen, onTap: onToggleWeek!),
          ],
        ],
      ),
    );
  }
}

/// The ⋯ beside the title: folds the week strip; turns a quarter when shut.
class _WeekKey extends StatefulWidget {
  final bool open;
  final VoidCallback onTap;

  const _WeekKey({required this.open, required this.onTap});

  @override
  State<_WeekKey> createState() => _WeekKeyState();
}

class _WeekKeyState extends State<_WeekKey> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final spring = AppMotion.settle(AppMotion.fastSpatial);
    return Semantics(
      button: true,
      label: widget.open ? 'Fold the week' : 'Show the week',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.9 : 1,
          duration: reduce
              ? Duration.zero
              : _down
              ? const Duration(milliseconds: 90)
              : spring,
          curve: _down
              ? Curves.easeOut
              : AppMotion.curve(AppMotion.fastSpatial),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: c.border),
            ),
            child: AnimatedRotation(
              turns: widget.open ? 0 : 0.25,
              duration: reduce ? Duration.zero : spring,
              curve: AppMotion.curve(AppMotion.fastSpatial),
              child: Icon(Icons.more_horiz_rounded, size: 20, color: c.muted),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens and shuts [child] by height, fading with it (the week strip).
class HomeFold extends StatelessWidget {
  final bool open;
  final Widget child;

  const HomeFold({super.key, required this.open, required this.child});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return ClipRect(
      child: EaseSize(
        duration: AppMotion.settle(AppMotion.defaultSpatial),
        curve: AppMotion.curve(AppMotion.defaultSpatial),
        alignment: Alignment.topCenter,
        child: AnimatedOpacity(
          opacity: open ? 1 : 0,
          duration: reduce ? Duration.zero : AppMotion.effectsDuration,
          curve: AppMotion.effects,
          child: open
              ? child
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ),
    );
  }
}

// ── money line ─────────────────────────────────────────────────────────────

/// A mini pace ring, "₱1,068 a day" and "5 days to payday · ₱5,340 left".
/// The amount's digits roll when it changes.
class HomeMoneyLine extends StatelessWidget {
  final CutoffMoney money;
  final VoidCallback onOpen;
  final VoidCallback? onSetBudget;
  final int toReview;

  const HomeMoneyLine({
    super.key,
    required this.money,
    required this.onOpen,
    this.onSetBudget,
    this.toReview = 0,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cur = money.currency;
    final hasBudget = money.budget != null;
    final perDay = money.perDayLeft;
    final days = money.daysLeft;
    final daysText = days <= 0
        ? 'Payday today'
        : '$days ${days == 1 ? 'day' : 'days'} to payday';
    final rest = hasBudget
        ? (money.left! < 0
              ? '${formatWholeAmount(-money.left!, cur)} over'
              : '${formatWholeAmount(money.left!, cur)} left')
        : '${formatWholeAmount(money.spent, cur)} spent';
    final ringColor = switch (money.status) {
      PaceStatus.overBudget => c.expense,
      PaceStatus.overPace => c.warning,
      _ => c.income,
    };
    // With a budget the ring is what's been spent of it; without one, how
    // far through the cutoff today is.
    final progress = hasBudget && money.budget!.amount > 0
        ? money.spent / money.budget!.amount
        : money.dayIndex / math.max(1, money.cutoff.totalDays);
    final amount = perDay ?? money.perDaySpent;
    return Semantics(
      button: true,
      label:
          '${formatWholeAmount(amount, cur)} a day${perDay == null ? ' so far' : ''}, $daysText, $rest',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(AppRadius.panel),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              children: [
                PaceRing(
                  progress: progress,
                  color: hasBudget ? ringColor : c.muted,
                  track: c.border,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          RollingText(
                            formatWholeAmount(amount, cur),
                            style: TextStyle(
                              fontSize: AppType.t15,
                              fontWeight: FontWeight.w600,
                              color: c.fg,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              fontFamilyFallback: _fallback,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              perDay == null ? ' a day so far' : ' a day',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppType.t15,
                                color: c.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$daysText · $rest',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppType.t12,
                          color: c.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontFamilyFallback: _fallback,
                        ),
                      ),
                    ],
                  ),
                ),
                if (toReview > 0)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                    ),
                    child: Text(
                      '$toReview to review',
                      style: TextStyle(
                        fontSize: AppType.t11,
                        fontWeight: FontWeight.w600,
                        color: c.accent,
                      ),
                    ),
                  )
                else if (!hasBudget && onSetBudget != null)
                  TextButton(
                    onPressed: onSetBudget,
                    style: TextButton.styleFrom(
                      foregroundColor: c.accent,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Set budget'),
                  )
                else
                  Icon(Icons.chevron_right_rounded, size: 20, color: c.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small ring that fills on the slow spatial spring.
class PaceRing extends StatelessWidget {
  final double progress;
  final Color color;
  final Color track;
  final double size;

  const PaceRing({
    super.key,
    required this.progress,
    required this.color,
    required this.track,
    this.size = 30,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
      duration: reduce
          ? Duration.zero
          : AppMotion.settle(AppMotion.slowSpatial),
      curve: AppMotion.curve(AppMotion.slowSpatial),
      builder: (context, v, _) => CustomPaint(
        size: Size.square(size),
        painter: _RingPainter(v, color, track),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double v;
  final Color color;
  final Color track;

  _RingPainter(this.v, this.color, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 4.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = track);
    if (v <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * v.clamp(0.0, 1.0),
      false,
      p..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.v != v || old.color != color || old.track != track;
}

/// Text whose changed characters roll in from below, one column each, like
/// an odometer; unchanged characters stay still.
class RollingText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const RollingText(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final chars = text.characters.toList();
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: ClipRect(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < chars.length; i++)
              AnimatedSwitcher(
                duration: reduce
                    ? Duration.zero
                    : AppMotion.settle(AppMotion.defaultSpatial),
                switchInCurve: AppMotion.curve(AppMotion.defaultSpatial),
                switchOutCurve: AppMotion.effects,
                transitionBuilder: (child, anim) {
                  final incoming =
                      child.key == ValueKey('${chars.length}-$i-${chars[i]}');
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: Offset(0, incoming ? 0.8 : -0.8),
                      end: Offset.zero,
                    ).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  );
                },
                child: Text(
                  chars[i],
                  key: ValueKey('${chars.length}-$i-${chars[i]}'),
                  style: style,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── timeline ───────────────────────────────────────────────────────────────

/// A task finished today, for its section's done line.
class HomeDoneItem {
  final String noteId;
  final String raw;
  final String text;
  final TodayGroup group;

  const HomeDoneItem({
    required this.noteId,
    required this.raw,
    required this.text,
    required this.group,
  });

  String get key => '$noteId|$raw';

  Map<String, Object> toJson() => {
    'n': noteId,
    'r': raw,
    't': text,
    'g': group.index,
  };

  static HomeDoneItem? fromJson(Object? j) {
    if (j is! Map) return null;
    final g = j['g'];
    if (j['n'] is! String || j['r'] is! String || j['t'] is! String) {
      return null;
    }
    if (g is! int || g < 0 || g >= TodayGroup.values.length) return null;
    return HomeDoneItem(
      noteId: j['n'] as String,
      raw: j['r'] as String,
      text: j['t'] as String,
      group: TodayGroup.values[g],
    );
  }
}

const _sections = [
  (TodayGroup.anyTime, 'ANYTIME', Icons.all_inclusive_rounded),
  (TodayGroup.morning, 'MORNING', Icons.wb_twilight_rounded),
  (TodayGroup.afternoon, 'AFTERNOON', Icons.wb_sunny_outlined),
  (TodayGroup.evening, 'EVENING', Icons.nights_stay_outlined),
];

TodayGroup _sectionOf(TodayItem i) =>
    i.group == TodayGroup.overdue ? TodayGroup.anyTime : i.group;

/// When today a habit's time falls; null for any time.
DateTime? _habitAt(Habit h, DateTime now) {
  final t = habitTime(h);
  return t == null ? null : DateTime(now.year, now.month, now.day, t.$1, t.$2);
}

TodayGroup _habitSection(Habit h) => switch (habitTime(h)?.$1) {
  null => TodayGroup.anyTime,
  < 12 => TodayGroup.morning,
  < 17 => TodayGroup.afternoon,
  _ => TodayGroup.evening,
};

/// "in 3 h 40 min", "in 25 min", "now".
String countdown(Duration d) {
  final m = d.inMinutes;
  if (m <= 0) return 'now';
  if (m < 60) return 'in $m min';
  final h = m ~/ 60;
  final r = m % 60;
  return r == 0 ? 'in $h h' : 'in $h h $r min';
}

/// The now line, the Up next card and the day's four sections.
class HomeTimeline extends StatefulWidget {
  final TodayPlan plan;

  /// Home's clock (tests pin it); read again each minute for the countdown.
  final DateTime Function() clock;
  final List<HomeDoneItem> doneToday;
  final Set<String> reminders;
  final ValueChanged<TodayItem> onComplete;
  final ValueChanged<TodayItem> onTomorrow;
  final ValueChanged<TodayItem> onOpen;
  final ValueChanged<HomeDoneItem> onUndone;

  /// Today's spending, newest last, for the row under the now line.
  final List<HomeSpent> spent;
  final String? currency;

  /// Ticks or unticks one of a task's subtasks.
  final void Function(TodayItem item, ChecklistItem sub)? onToggleSub;

  /// Habits due today, done or not: they sit among the tasks at their time.
  final List<Habit> habits;

  /// The check or +: done, or one more of a counted habit.
  final ValueChanged<Habit>? onHabitTick;
  final ValueChanged<Habit>? onHabitDone;
  final ValueChanged<Habit>? onHabitUndone;
  final ValueChanged<Habit>? onHabitOpen;

  const HomeTimeline({
    super.key,
    required this.plan,
    required this.clock,
    required this.doneToday,
    required this.reminders,
    required this.onComplete,
    required this.onTomorrow,
    required this.onOpen,
    required this.onUndone,
    this.spent = const [],
    this.currency,
    this.onToggleSub,
    this.habits = const [],
    this.onHabitTick,
    this.onHabitDone,
    this.onHabitUndone,
    this.onHabitOpen,
  });

  @override
  State<HomeTimeline> createState() => _HomeTimelineState();
}

class _Linger {
  final TodayItem item;
  final TodayGroup group;
  final int index;
  final String doneKey;

  _Linger(this.item, this.group, this.index)
    : doneKey = '${item.note.id}|${item.raw}';
}

class _HomeTimelineState extends State<HomeTimeline> {
  Timer? _tick;

  /// Ticked rows staying visibly done for a beat before they tidy away.
  final _lingering = <String, _Linger>{};
  final _habitsLingering = <String>{};
  final _openDone = <TodayGroup>{};
  final _openSubs = <String>{};
  bool _spentOpen = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(HomeTimeline old) {
    super.didUpdateWidget(old);
    // Undone while it was still tidying away: it's an open task again.
    final open = {for (final i in _items()) (i.key, i.raw)};
    _lingering.removeWhere((_, l) => open.contains((l.item.key, l.item.raw)));
    final today = epochDayOf(widget.clock());
    final done = {
      for (final h in widget.habits)
        if (h.isDoneOn(today)) h.id,
    };
    _habitsLingering.removeWhere((id) => !done.contains(id));
  }

  void _tickHabit(Habit h, int today) {
    widget.onHabitTick?.call(h);
    if (h.isDoneOn(today)) setState(() => _habitsLingering.add(h.id));
  }

  TodayItem? _upNext(DateTime now) {
    final timed =
        widget.plan.dueToday
            .where((i) => i.when?.hour != null && i.when!.at.isAfter(now))
            .toList()
          ..sort((a, b) => a.when!.at.compareTo(b.when!.at));
    return timed.isEmpty ? null : timed.first;
  }

  List<TodayItem> _items() => [
    ...widget.plan.overdue,
    ...widget.plan.dueToday,
    if (widget.plan.isQuiet)
      ...widget.plan.undatedShown
    else
      ...widget.plan.undated.take(3),
  ];

  void _tickItem(TodayItem item, int index) {
    setState(() {
      _lingering[item.key] = _Linger(item, _sectionOf(item), index);
    });
    widget.onComplete(item);
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    final next = _upNext(now);
    final all = _items();
    final today = epochDayOf(now);
    final openHabits = [
      for (final h in widget.habits)
        if (!h.isDoneOn(today)) h,
    ];
    final until = [
      ?next?.when!.at,
      for (final h in openHabits)
        if (_habitAt(h, now) case final at? when at.isAfter(now)) at,
    ].fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
    // The now line leads while something timed is still ahead; once
    // nothing is, it sits after the day's tasks ("Nothing else today").
    final nowBlock = <Widget>[
      _NowLine(now: now, until: until),
      if (widget.spent.isNotEmpty)
        _SpentRow(
          spent: widget.spent,
          currency: widget.currency,
          open: _spentOpen,
          onToggle: () => setState(() => _spentOpen = !_spentOpen),
        ),
    ];
    final nowAtEnd =
        until == null && (all.isNotEmpty || openHabits.isNotEmpty);
    final children = <Widget>[if (!nowAtEnd) ...nowBlock];
    final hasAnything =
        all.isNotEmpty ||
        widget.habits.isNotEmpty ||
        widget.doneToday.isNotEmpty ||
        _lingering.isNotEmpty;

    if (next != null) {
      children.add(_label(context, 'UP NEXT', Icons.bolt_rounded, null));
      children.add(
        _UpNextCard(
          item: next,
          now: now,
          onDone: () => widget.onComplete(next),
          onTomorrow: () => widget.onTomorrow(next),
          onOpen: () => widget.onOpen(next),
        ),
      );
    }

    for (final (group, label, icon) in _sections) {
      final open = all
          .where((i) => _sectionOf(i) == group && i.key != next?.key)
          .toList();
      if (group != TodayGroup.anyTime) {
        open.sort((a, b) => a.when!.at.compareTo(b.when!.at));
      }
      final rows = <(TodayItem, bool)>[for (final i in open) (i, false)];
      final linger = _lingering.values.where((l) => l.group == group).toList()
        ..sort((a, b) => a.index.compareTo(b.index));
      for (final l in linger) {
        if (rows.any((r) => r.$1.key == l.item.key)) continue;
        rows.insert(math.min(l.index, rows.length), (l.item, true));
      }
      final lingerKeys = {for (final l in _lingering.values) l.doneKey};
      final done = widget.doneToday
          .where((d) => d.group == group && !lingerKeys.contains(d.key))
          .toList();
      final dashed = group == TodayGroup.anyTime;
      final habits = widget.habits
          .where((h) => _habitSection(h) == group)
          .toList();
      final habitRows = habits
          .where((h) => !h.isDoneOn(today) || _habitsLingering.contains(h.id))
          .toList();
      final habitsDone = habits.where((h) => !habitRows.contains(h)).toList();
      // All of it done: the whole section leaves, done line and all.
      if (rows.isEmpty && habitRows.isEmpty) continue;
      children.add(
        _label(
          context,
          label,
          icon,
          open.length + habitRows.where((h) => !h.isDoneOn(today)).length,
        ),
      );
      if (!dashed) {
        habitRows.sort(
          (a, b) => _habitAt(a, now)!.compareTo(_habitAt(b, now)!),
        );
      }
      // Habits lead Anytime; in the timed parts they stand at their time.
      var nextHabit = 0;
      void addHabits(DateTime? before) {
        for (; nextHabit < habitRows.length; nextHabit++) {
          final h = habitRows[nextHabit];
          if (before != null && _habitAt(h, now)?.isAfter(before) == true) {
            return;
          }
          children.add(
            _HabitTimelineRow(
              key: ValueKey('habit-${h.id}'),
              habit: h,
              today: today,
              dashed: dashed,
              onTick: () => _tickHabit(h, today),
              onSwipeDone: () => widget.onHabitDone?.call(h),
              onOpen: () => widget.onHabitOpen?.call(h),
              onGone: () {
                if (mounted) setState(() => _habitsLingering.remove(h.id));
              },
            ),
          );
        }
      }

      if (dashed) addHabits(null);
      for (var i = 0; i < rows.length; i++) {
        final (item, lingering) = rows[i];
        final habitsBefore = nextHabit;
        if (!dashed) addHabits(item.when!.at);
        // "1 h free" between timed tasks an hour or more apart.
        if (!dashed && i > 0 && nextHabit == habitsBefore) {
          final prev = rows[i - 1].$1.when!;
          final prevEnd = prev.at.add(Duration(minutes: prev.minutes ?? 30));
          final gap = item.when!.at.difference(prevEnd);
          if (gap.inMinutes >= 60) {
            children.add(_FreeGap(key: ValueKey('gap-${item.key}'), gap: gap));
          }
        }
        final subsOpen = _openSubs.contains(item.key);
        children.add(
          _TimelineRow(
            key: ValueKey('row-${item.key}'),
            item: item,
            now: now,
            done: lingering,
            dashed: dashed,
            subsOpen: subsOpen,
            onToggleSubs: () => setState(() {
              if (!_openSubs.remove(item.key)) _openSubs.add(item.key);
            }),
            onToggleSub: widget.onToggleSub == null
                ? null
                : (sub) => widget.onToggleSub!(item, sub),
            bell: widget.reminders.contains('${item.note.id}|${item.raw}'),
            onTick: () => _tickItem(item, i),
            onSwipeDone: () => widget.onComplete(item),
            onTomorrow: () => widget.onTomorrow(item),
            onOpen: () => widget.onOpen(item),
            onGone: () {
              if (mounted) setState(() => _lingering.remove(item.key));
            },
          ),
        );
      }
      addHabits(null);
      if (done.isNotEmpty || habitsDone.isNotEmpty) {
        final expanded = _openDone.contains(group);
        children.add(
          TaskCompletedToggle(
            count: done.length + habitsDone.length,
            expanded: expanded,
            names: [
              for (final d in done.reversed) d.text,
              for (final h in habitsDone) h.name,
            ],
            onToggle: () => setState(() {
              if (!_openDone.remove(group)) _openDone.add(group);
            }),
          ),
        );
        if (expanded) {
          for (final d in done.reversed) {
            children.add(
              TaskRow(
                key: ValueKey('done-${d.key}'),
                done: true,
                dense: true,
                text: d.text,
                onToggle: () => widget.onUndone(d),
              ),
            );
          }
          for (final h in habitsDone) {
            children.add(
              TaskRow(
                key: ValueKey('done-habit-${h.id}'),
                done: true,
                dense: true,
                text: h.name,
                onToggle: () => widget.onHabitUndone?.call(h),
              ),
            );
          }
        }
      }
    }

    if (nowAtEnd) {
      children.add(const SizedBox(height: 8));
      children.addAll(nowBlock);
    }

    if (!hasAnything) {
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(
            'Nothing planned. Tap + to add a task.',
            style: TextStyle(
              fontSize: AppType.t13_5,
              color: context.colors.muted,
            ),
          ),
        ),
      );
    }

    return EaseSize(
      duration: AppMotion.settle(AppMotion.standardFastSpatial),
      curve: AppMotion.curve(AppMotion.standardFastSpatial),
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _label(
    BuildContext context,
    String text,
    IconData icon,
    int? n,
  ) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
      child: Row(
        children: [
          Icon(icon, size: 15, color: c.muted),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: AppType.t11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.9,
              color: c.muted,
            ),
          ),
          // At 0 it says Done, for the moment before the section leaves.
          if (n != null) ...[const SizedBox(width: 6), _CountChip(n: n)],
        ],
      ),
    );
  }
}

/// The open count beside a section label; bounces when it changes.
class _CountChip extends StatelessWidget {
  final int n;

  const _CountChip({required this.n});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(n),
      tween: Tween(begin: reduce ? 1 : 0.7, end: 1),
      duration: reduce
          ? Duration.zero
          : AppMotion.settle(AppMotion.fastSpatial),
      curve: AppMotion.curve(AppMotion.fastSpatial),
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: n == 0
              ? c.accent.withValues(alpha: 0.15)
              : c.fg.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: n == 0
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, size: 13, color: c.accent),
                  const SizedBox(width: 2),
                  Text(
                    'Done',
                    style: TextStyle(
                      fontSize: AppType.t11,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                    ),
                  ),
                ],
              )
            : Text(
                '$n',
                style: TextStyle(
                  fontSize: AppType.t11,
                  fontWeight: FontWeight.w600,
                  color: c.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
      ),
    );
  }
}

/// "10:20" in an accent pill, "Free until 2:00 PM", and a hairline.
class _NowLine extends StatelessWidget {
  final DateTime now;

  /// When the next timed task or habit starts.
  final DateTime? until;

  const _NowLine({required this.now, required this.until});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final time =
        '$h:${now.minute.toString().padLeft(2, '0')} '
        '${now.hour < 12 ? 'AM' : 'PM'}';
    final at = until;
    final free = at == null
        ? 'Nothing else today'
        // The start only: "Free until 2:00 PM", never the range.
        : 'Free until ${clockRange(SpokenWhen(at, hour: at.hour, minute: at.minute))}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 4, 0),
      child: Row(
        children: [
          // On the spine, where the capsules sit: where "now" falls among
          // the day's tasks.
          Semantics(
            label: 'Now, $time',
            excludeSemantics: true,
            child: SizedBox(
              width: 48,
              height: 20,
              child: Center(
                child: Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.accent.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: c.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              free,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1,
              color: c.accent.withValues(alpha: 0.35),
            ),
          ),
        ],
      ),
    );
  }
}

/// The next timed task, big: countdown, time, title, Done and Tomorrow.
/// The card swaps to the following task with a small spring when one ends.
class _UpNextCard extends StatelessWidget {
  final TodayItem item;
  final DateTime now;
  final VoidCallback onDone;
  final VoidCallback onTomorrow;
  final VoidCallback onOpen;

  const _UpNextCard({
    required this.item,
    required this.now,
    required this.onDone,
    required this.onTomorrow,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final card = Material(
      key: ValueKey('up-${item.key}'),
      color: c.surface,
      borderRadius: BorderRadius.circular(AppRadius.panel),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 44,
                  height: 56,
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(taskIcon(item.text), size: 22, color: c.onAccent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: countdown(item.when!.at.difference(now)),
                            style: TextStyle(
                              color: c.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextSpan(
                            text: ' · ${item.timeLabel} · ${item.note.title}',
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppType.t12,
                        color: c.muted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.text,
                      style: TextStyle(
                        fontSize: AppType.t22,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                        height: 1.2,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            onDone();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: c.accent,
                            foregroundColor: c.onAccent,
                            minimumSize: const Size(0, 40),
                          ),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Done'),
                        ),
                        OutlinedButton(
                          onPressed: onTomorrow,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.fg,
                            side: BorderSide(color: c.border),
                            minimumSize: const Size(0, 40),
                          ),
                          child: const Text('Tomorrow'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return AnimatedSwitcher(
      duration: reduce
          ? Duration.zero
          : AppMotion.settle(AppMotion.defaultSpatial),
      switchInCurve: AppMotion.curve(AppMotion.defaultSpatial),
      switchOutCurve: AppMotion.effects,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 0.94, end: 1.0).animate(anim),
          child: child,
        ),
      ),
      // Full width, top-aligned (the default centres a shrink-wrapped card).
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      child: SizedBox(
        key: ValueKey('up-${item.key}'),
        width: double.infinity,
        child: card,
      ),
    );
  }
}

/// One task on the day: a capsule on the spine, the meta above the title,
/// the check on the right. Ticked, it stays done for 1.2 s, then folds away.
class _TimelineRow extends StatelessWidget {
  final TodayItem item;
  final DateTime now;
  final bool done;
  final bool bell;

  /// Anytime's spine is dashed; the timed parts' is solid.
  final bool dashed;
  final bool subsOpen;
  final VoidCallback? onToggleSubs;
  final ValueChanged<ChecklistItem>? onToggleSub;
  final VoidCallback onTick;
  final VoidCallback onSwipeDone;
  final VoidCallback onTomorrow;
  final VoidCallback onOpen;
  final VoidCallback onGone;

  const _TimelineRow({
    super.key,
    required this.item,
    required this.now,
    required this.done,
    required this.bell,
    this.dashed = false,
    this.subsOpen = false,
    this.onToggleSubs,
    this.onToggleSub,
    required this.onTick,
    required this.onSwipeDone,
    required this.onTomorrow,
    required this.onOpen,
    required this.onGone,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final overdue = item.standing == TaskStanding.overdue;
    final timed = item.when?.hour != null && !overdue;
    final subs = item.subtasks;
    // Missed: a timed task still open after its end (half an hour when no
    // length was given). Amber like overdue, any time of day.
    final missed =
        timed &&
        !done &&
        now.isAfter(
          item.when!.at.add(Duration(minutes: item.when!.minutes ?? 30)),
        );
    // The capsule: accent for a timed task, amber when overdue or missed,
    // quiet grey for anytime; taller the longer the task
    // (docs/home-redesign/final).
    final capColor = done
        ? c.accent
        : overdue || missed
        ? Color.lerp(c.warning, Colors.black, 0.25)!
        : timed
        ? c.accent
        : c.fg.withValues(alpha: 0.14);
    final capIcon = done || overdue || timed ? c.onAccent : c.fg;
    final capHeight = timed
        ? math.max(36.0, (item.when!.minutes ?? 0) * 1.4)
        : 36.0;
    final metaStyle = TextStyle(
      fontSize: AppType.t12,
      height: 1.35,
      color: c.muted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final row = LandGlow(
      landedKey: item.text,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Row(
          children: [
            // The spine column: the line runs through, the capsule sits on it.
            SizedBox(
              width: 48,
              child: CustomPaint(
                painter: _SpinePainter(color: c.border, dashed: dashed),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Center(
                    child: AnimatedScale(
                      scale: done ? 0.92 : 1,
                      duration: reduce
                          ? Duration.zero
                          : AppMotion.settle(AppMotion.fastSpatial),
                      curve: AppMotion.curve(AppMotion.fastSpatial),
                      child: AnimatedContainer(
                        duration: reduce
                            ? Duration.zero
                            : AppMotion.effectsDuration,
                        curve: AppMotion.effects,
                        width: 36,
                        height: capHeight,
                        decoration: BoxDecoration(
                          color: capColor,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: ExcludeSemantics(
                          child: Icon(
                            taskIcon(item.text),
                            size: 18,
                            color: capIcon,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text.rich(
                              TextSpan(
                                style: metaStyle,
                                children: [
                                  if (overdue) ...[
                                    TextSpan(
                                      text:
                                          'Due ${dueLabel(item.when!.day, now)}',
                                      style: TextStyle(
                                        color: done ? c.muted : c.warning,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    TextSpan(text: ' · ${item.note.title}'),
                                  ] else if (missed) ...[
                                    TextSpan(
                                      text: 'Missed',
                                      style: TextStyle(
                                        color: c.warning,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    TextSpan(text: ' · ${item.timeLabel}'),
                                  ] else
                                    TextSpan(
                                      text: item.timeLabel.isNotEmpty
                                          ? item.timeLabel
                                          : item.note.title,
                                    ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (subs.isNotEmpty)
                            _SubsLink(
                              count: subs.length,
                              open: subsOpen,
                              onTap: onToggleSubs,
                            ),
                          if (bell) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 13,
                              color: c.accent,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      StrikeText(
                        text: item.text,
                        done: done,
                        strikeColor: c.muted,
                        style: taskTextStyle(
                          context,
                          done: done,
                          strike: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 40,
              child: Center(
                child: TaskCheck(
                  done: done,
                  onTap: done ? () {} : onTick,
                  semanticsLabel: done
                      ? '${item.text} done'
                      : 'Complete ${item.text}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final subList = subs.isEmpty
        ? null
        : HomeFold(
            open: subsOpen,
            child: CustomPaint(
              painter: _SpinePainter(
                color: c.border,
                dashed: dashed,
                inset: 24,
              ),
              child: Padding(
                padding: const EdgeInsets.only(left: 54, bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final sub in subs)
                      _SubRow(
                        sub: sub,
                        onTap: onToggleSub == null
                            ? null
                            : () => onToggleSub!(sub),
                      ),
                  ],
                ),
              ),
            ),
          );
    return _FoldAway(
      done: done,
      onGone: onGone,
      // Same tree done or not, so the tick animates in place.
      child: SwipeRow(
          start: done
              ? null
              : SwipeAction(
                  icon: Icons.check_rounded,
                  label: 'Done',
                  color: c.accent,
                  onCommit: onSwipeDone,
                ),
          end: done
              ? null
              : SwipeAction(
                  icon: Icons.east_rounded,
                  label: 'Tomorrow',
                  color: c.warning,
                  onCommit: onTomorrow,
                ),
          child: subList == null
              ? row
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [row, subList],
                ),
      ),
    );
  }
}

/// A row that, once [done], stays 1.2 s and then folds away.
class _FoldAway extends StatefulWidget {
  final bool done;
  final VoidCallback onGone;
  final Widget child;

  const _FoldAway({
    required this.done,
    required this.onGone,
    required this.child,
  });

  @override
  State<_FoldAway> createState() => _FoldAwayState();
}

class _FoldAwayState extends State<_FoldAway>
    with SingleTickerProviderStateMixin {
  late final AnimationController _size;
  Timer? _linger;

  @override
  void initState() {
    super.initState();
    _size = AnimationController.unbounded(vsync: this, value: 1);
    if (widget.done) _scheduleLeave();
  }

  @override
  void didUpdateWidget(_FoldAway old) {
    super.didUpdateWidget(old);
    if (widget.done && !old.done) {
      _scheduleLeave();
    } else if (!widget.done && old.done) {
      _linger?.cancel();
      _size.value = 1;
    }
  }

  void _scheduleLeave() {
    _linger?.cancel();
    _linger = Timer(const Duration(milliseconds: 1200), () async {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        widget.onGone();
        return;
      }
      await _size
          .animateWith(SpringSimulation(AppMotion.standardFastSpatial, 1, 0, 0))
          .orCancel
          .then((_) {}, onError: (_) {});
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    _linger?.cancel();
    _size.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizeTransition(
    sizeFactor: _size.drive(const _Unit()),
    axisAlignment: -1,
    child: FadeTransition(
      opacity: _size.drive(const _Unit()),
      child: widget.child,
    ),
  );
}

/// A habit on the day: its week's ring on the spine, its plan over its
/// name, and the check, or a + that adds one to a counted habit.
class _HabitTimelineRow extends StatelessWidget {
  final Habit habit;
  final int today;
  final bool dashed;
  final VoidCallback onTick;
  final VoidCallback onSwipeDone;
  final VoidCallback onOpen;
  final VoidCallback onGone;

  const _HabitTimelineRow({
    super.key,
    required this.habit,
    required this.today,
    required this.dashed,
    required this.onTick,
    required this.onSwipeDone,
    required this.onOpen,
    required this.onGone,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = habit.isDoneOn(today);
    final repaired = done ? repairedWords(habit, today) : null;
    final meta = habitTodayMeta(habit, today);
    return _FoldAway(
      done: done,
      onGone: onGone,
      child: SwipeRow(
        start: done
            ? null
            : SwipeAction(
                icon: Icons.check_rounded,
                label: 'Done',
                color: c.accent,
                onCommit: onSwipeDone,
              ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                child: CustomPaint(
                  painter: _SpinePainter(color: c.border, dashed: dashed),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Center(
                      child: HabitRing(
                        habit: habit,
                        today: today,
                        fill: c.listBg,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  button: true,
                  label: '${habit.name}, $meta',
                  excludeSemantics: true,
                  onTap: onOpen,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            repaired == null
                                ? TextSpan(text: meta)
                                : TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Streak repaired',
                                        style: TextStyle(
                                          color: c.accent,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      TextSpan(text: ' · $repaired'),
                                    ],
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppType.t12,
                              height: 1.35,
                              color: c.muted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          StrikeText(
                            text: habit.name,
                            done: done,
                            strikeColor: c.muted,
                            style: taskTextStyle(
                              context,
                              done: done,
                              strike: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 40,
                child: Center(
                  child: habit.isCounted && !done
                      ? _AddOne(
                          label:
                              'Add one to ${habit.name}, '
                              '${habit.amountOn(today)} of ${habit.goal}',
                          onTap: onTick,
                        )
                      : TaskCheck(
                          done: done,
                          onTap: done ? () {} : onTick,
                          semanticsLabel: done
                              ? '${habit.name} done'
                              : 'Complete ${habit.name}',
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The + where a counted habit's check would be.
class _AddOne extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _AddOne({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        radius: 22,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: SizedBox(
          width: 40,
          height: 44,
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c.accent, width: 2),
              ),
              child: Icon(Icons.add_rounded, size: 18, color: c.accent),
            ),
          ),
        ),
      ),
    );
  }
}

/// The vertical line Home's rows hang on, through the middle of the 48 px
/// capsule column ([inset] from the left edge, 24 by default); dashed for
/// anytime, which has no clock order.
class _SpinePainter extends CustomPainter {
  final Color color;
  final bool dashed;
  final double inset;

  const _SpinePainter({
    required this.color,
    this.dashed = false,
    this.inset = 24,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final x = inset;
    if (!dashed) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      return;
    }
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, math.min(y + 4, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SpinePainter old) =>
      old.color != color || old.dashed != dashed || old.inset != inset;
}

/// " · 2 subtasks ▾" in a row's meta line; opens the list under the row.
class _SubsLink extends StatelessWidget {
  final int count;
  final bool open;
  final VoidCallback? onTap;

  const _SubsLink({required this.count, required this.open, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '$count subtasks, ${open ? 'hide' : 'show'}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ' · $count subtask${count == 1 ? '' : 's'}',
                style: TextStyle(
                  fontSize: AppType.t12,
                  height: 1.35,
                  color: c.accent,
                ),
              ),
              Icon(
                open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                size: 14,
                color: c.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One subtask under its task: a small circle (ticked in the accent) and
/// its text, struck through when done.
class _SubRow extends StatelessWidget {
  final ChecklistItem sub;
  final VoidCallback? onTap;

  const _SubRow({required this.sub, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = stripTaskDate(sub.text);
    return Semantics(
      button: onTap != null,
      checked: sub.done,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: SizedBox(
          height: 30,
          child: Row(
            children: [
              Icon(
                sub.done
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: sub.done ? c.accent : c.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppType.t13_5,
                    color: c.muted,
                    decoration: sub.done ? TextDecoration.lineThrough : null,
                    decorationColor: c.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "1 h free" between two timed tasks, on the spine.
class _FreeGap extends StatelessWidget {
  final Duration gap;

  const _FreeGap({super.key, required this.gap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = gap.inMinutes;
    final h = m ~/ 60;
    final r = m % 60;
    final text = [if (h > 0) '$h h', if (r > 0) '$r min'].join(' ');
    return CustomPaint(
      painter: _SpinePainter(color: c.border),
      child: SizedBox(
        height: 26,
        child: Padding(
          padding: const EdgeInsets.only(left: 54),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '$text free',
              style: TextStyle(
                fontSize: AppType.t12,
                color: c.muted.withValues(alpha: 0.8),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "₱430 spent · Coffee, Lunch" under the now line, with a green dot on the
/// spine; tap to see each amount. Glows when it was just logged.
class _SpentRow extends StatelessWidget {
  final List<HomeSpent> spent;
  final String? currency;
  final bool open;
  final VoidCallback onToggle;

  const _SpentRow({
    required this.spent,
    required this.currency,
    required this.open,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = spent.fold<int>(0, (a, b) => a + b.minor);
    final amount = TextStyle(color: c.income, fontWeight: FontWeight.w600);
    final text = open
        ? TextSpan(
            children: [
              for (var i = 0; i < spent.length; i++) ...[
                if (i > 0) const TextSpan(text: ' · '),
                TextSpan(text: '${spent[i].label} '),
                TextSpan(
                  text: formatWholeAmount(spent[i].minor, currency),
                  style: amount,
                ),
              ],
            ],
          )
        : TextSpan(
            children: [
              TextSpan(text: formatWholeAmount(total, currency), style: amount),
              TextSpan(
                text: ' spent · ${spent.map((e) => e.label).join(', ')}',
              ),
            ],
          );
    return LandGlow(
      landedKey: spent.last.id,
      child: Semantics(
        button: true,
        label:
            '${formatWholeAmount(total, currency)} spent today, '
            '${open ? 'hide' : 'show'} each',
        excludeSemantics: true,
        onTap: onToggle,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onToggle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  height: 40,
                  child: CustomPaint(
                    painter: _SpinePainter(color: c.border),
                    child: Center(
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: c.income,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.bg, width: 3),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text.rich(
                    text,
                    maxLines: open ? 3 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.t13_5, color: c.fg),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Icon(
                    open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 16,
                    color: c.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A spring's value held to 0–1 (its slight undershoot would be a negative
/// height).
class _Unit extends Animatable<double> {
  const _Unit();

  @override
  double transform(double t) => t.clamp(0.0, 1.0);
}

/// Evenings, under the timeline: "3 still open · Move to tomorrow · Leave
/// it". One quiet line instead of a second list of the same tasks.
class HomeLeftoverLine extends StatelessWidget {
  final int count;
  final VoidCallback onMoveAll;
  final VoidCallback onLeave;

  const HomeLeftoverLine({
    super.key,
    required this.count,
    required this.onMoveAll,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: c.border),
      ),
      // One line when it fits; on a narrow phone or at a large text size
      // the buttons drop under the count instead of being cut off.
      child: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        overflowSpacing: 2,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.east_rounded, size: 18, color: c.muted),
                const SizedBox(width: 10),
                Text(
                  '$count still open',
                  style: TextStyle(fontSize: AppType.t13_5, color: c.fg),
                ),
              ],
            ),
          ),
          OverflowBar(
            spacing: 2,
            children: [
              FilledButton(
                onPressed: onMoveAll,
                style: FilledButton.styleFrom(
                  backgroundColor: c.fg,
                  foregroundColor: c.bg,
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                ),
                child: const Text('Move to tomorrow'),
              ),
              TextButton(
                onPressed: onLeave,
                style: TextButton.styleFrom(
                  foregroundColor: c.muted,
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text('Leave it'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
