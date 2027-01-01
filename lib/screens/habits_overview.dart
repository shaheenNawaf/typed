import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../habits/goal.dart';
import '../habits/habit.dart';
import '../habits/habit_book.dart';
import '../habits/habit_dates.dart';
import '../habits/habit_hue.dart';
import '../habits/habit_insights.dart';
import '../habits/habit_words.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/date_format.dart';
import '../widgets/day_grid.dart';
import '../widgets/goal_card.dart';
import '../widgets/habits_card.dart' show HabitGlyph;
import '../widgets/page_back.dart';

/// Every habit looked back on together: the month, the days, what went well,
/// and the goals they lead to.
class HabitsOverview extends StatefulWidget {
  /// Read on every build: an import swaps the whole book.
  final HabitBook Function() book;

  /// Fires whenever any habit or goal changed, here or elsewhere.
  final Listenable changes;

  /// Epoch day.
  final int Function() today;
  final ValueChanged<Habit> onOpenHabit;
  final ValueChanged<Goal> onOpenGoal;
  final ValueChanged<Goal> onAddToGoal;
  final VoidCallback onNewGoal;

  const HabitsOverview({
    super.key,
    required this.book,
    required this.changes,
    required this.today,
    required this.onOpenHabit,
    required this.onOpenGoal,
    required this.onAddToGoal,
    required this.onNewGoal,
  });

  @override
  State<HabitsOverview> createState() => _HabitsOverviewState();
}

class _HabitsOverviewState extends State<HabitsOverview> {
  Widget _label(BuildContext context, String text) => Semantics(
    header: true,
    child: Text(text, style: AppType.label(context.colors.fg)),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.listBg,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListenableBuilder(
              listenable: widget.changes,
              builder: (context, _) => _body(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final c = context.colors;
    final book = widget.book();
    final today = widget.today();
    final habits = book.active;
    final month = monthSoFar(habits, today);
    final news = worthKnowing(book, today);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        40 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        const SizedBox(
          height: 56,
          child: Align(
            alignment: Alignment.centerLeft,
            child: PageBack(to: 'Tasks'),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(
            'Habits',
            style: TextStyle(
              fontSize: AppType.t28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              height: 1.15,
              color: c.fg,
            ),
          ),
        ),
        if (month != null) ...[
          const SizedBox(height: 20),
          _MonthNumber(percent: month.percent, words: month.words),
        ],
        if (habits.isNotEmpty) ...[
          const SizedBox(height: 28),
          _AllDays(habits: habits, today: today),
        ],
        if (news.isNotEmpty) ...[
          const SizedBox(height: 32),
          _label(context, 'Worth knowing'),
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(AppRadius.panel),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, line) in news.indexed) ...[
                    if (i > 0) Divider(height: 1, color: c.border),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        // The cheer wraps whole.
                        line.replaceFirstMapped(
                          RegExp(r'(?<=[.!] ).+$'),
                          (m) => unbroken(m[0]!),
                        ),
                        style: TextStyle(
                          fontSize: AppType.t15,
                          height: 1.45,
                          color: c.fg,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (habits.isNotEmpty) ...[
          const SizedBox(height: 32),
          _label(context, monthName(dateOfEpochDay(today).month)),
          const SizedBox(height: 6),
          for (final h in habits)
            _HabitMonth(
              habit: h,
              hue: book.hueOf(h),
              today: today,
              onTap: () => widget.onOpenHabit(h),
            ),
        ],
        const SizedBox(height: 30),
        if (book.goals.isNotEmpty) _label(context, 'Goals'),
        for (final g in book.shownGoals) ...[
          const SizedBox(height: 10),
          GoalCard(
            key: ValueKey('goal-${g.id}'),
            goal: g,
            hue: book.hueOfGoal(g),
            today: today,
            onOpen: () => widget.onOpenGoal(g),
            onAdd:
                g.habitId == null &&
                    g.tracking == GoalTracking.metric &&
                    !g.isCompleted
                ? () => widget.onAddToGoal(g)
                : null,
          ),
        ],
        const SizedBox(height: 6),
        InkWell(
          onTap: widget.onNewGoal,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              children: [
                const SizedBox(width: 10),
                Icon(Icons.add_rounded, size: 22, color: c.muted),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'New goal',
                    style: TextStyle(fontSize: AppType.t15, color: c.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "90%" with the line that explains it beside it, or under it when the text
/// is too large to share the row.
class _MonthNumber extends StatelessWidget {
  final int percent;
  final String words;

  const _MonthNumber({required this.percent, required this.words});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final number = Text(
      '$percent%',
      style: TextStyle(
        fontSize: 56,
        height: 0.95,
        fontWeight: FontWeight.w700,
        letterSpacing: -2,
        color: c.fg,
      ),
    );
    final line = Text(
      words,
      style: TextStyle(fontSize: AppType.t13_5, height: 1.4, color: c.muted),
    );
    return MergeSemantics(
      child: MediaQuery.textScalerOf(context).scale(1) > 1.3
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [number, const SizedBox(height: 8), line],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                number,
                const SizedBox(width: 12),
                Expanded(child: line),
              ],
            ),
    );
  }
}

/// Each day lit by how much of it was done.
class _AllDays extends StatelessWidget {
  final List<Habit> habits;
  final int today;

  const _AllDays({required this.habits, required this.today});

  /// How much of [day] was done, 0 to 1; null when nothing was asked.
  double? _share(int day) {
    final s = dayShare(habits, day);
    if (s.due > 0) return s.done / s.due;
    return habits.any((h) => h.isDoneOn(day)) ? 1 : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = Theme.of(context).brightness;
    final began = habits.map((h) => h.createdAt).reduce(math.min);
    final none = c.fg.withValues(alpha: 0.16);

    BoxDecoration box(double? share, double radius) => BoxDecoration(
      color: share == 0 ? none : null,
      gradient: share == null || share == 0
          ? null
          : HabitHue.violet.lit(
              b,
              strength: 0.25 + 0.75 * share,
              ground: c.listBg,
            ),
      borderRadius: BorderRadius.circular(radius),
    );

    Widget key(double share) => Padding(
      padding: const EdgeInsets.only(left: 5),
      child: SizedBox.square(
        dimension: 12,
        child: DecoratedBox(decoration: box(share, 3)),
      ),
    );

    final run = spanShare(habits, DayGrid.span(began, today).$1, today, today);
    final legend = TextStyle(fontSize: AppType.t12, color: c.muted);
    return Semantics(
      container: true,
      label: 'Day by day: ${run.done} of ${run.due} done',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DayGrid(
            began: began,
            today: today,
            cell: (context, day, radius) {
              final share = day > today || day < began ? null : _share(day);
              final open = day == today && (share ?? 0) < 1;
              var look = box(open ? null : share, radius);
              if (open) {
                look = look.copyWith(
                  border: Border.all(color: c.accent, width: 2),
                );
              } else if (day > today) {
                look = look.copyWith(
                  border: Border.all(color: c.border.withValues(alpha: 0.7)),
                );
              } else if (day >= began && share == null) {
                look = look.copyWith(color: c.fg.withValues(alpha: 0.05));
              }
              return Padding(
                padding: DayGrid.inset(began, today, day),
                child: DecoratedBox(decoration: look),
              );
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('None', style: legend),
              for (final s in const [0.0, 0.34, 0.67, 1.0]) key(s),
              const SizedBox(width: 8),
              Text('All done', style: legend),
            ],
          ),
        ],
      ),
    );
  }
}

/// One habit's month: "10 of 11", and a bar in its own colour. An x-per-week
/// habit has no days it owes, so it only says how many it got.
class _HabitMonth extends StatelessWidget {
  final Habit habit;
  final HabitHue hue;
  final int today;
  final VoidCallback onTap;

  const _HabitMonth({
    required this.habit,
    required this.hue,
    required this.today,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = Theme.of(context).brightness;
    final m = monthScore(habit, today);
    final part = m.due == 0 ? 0.0 : m.done / m.due;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: Center(
                    child: HabitGlyph(
                      habit: habit,
                      size: 20,
                      color: hue.ink(b),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Expanded(
                            child: Text(
                              habit.name,
                              style: TextStyle(
                                fontSize: AppType.t15,
                                fontWeight: FontWeight.w500,
                                color: c.fg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            habit.isWeekly
                                ? '${m.done} ${m.done == 1 ? 'day' : 'days'}'
                                : '${m.done} of ${m.due}',
                            style: TextStyle(
                              fontSize: AppType.t13_5,
                              color: c.muted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (!habit.isWeekly) ...[
                        const SizedBox(height: 8),
                        _Bar(part: part, hue: hue),
                      ],
                    ],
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

class _Bar extends StatelessWidget {
  final double part;
  final HabitHue hue;

  const _Bar({required this.part, required this.hue});

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.border,
        borderRadius: BorderRadius.circular(3),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: part),
        duration: AppMotion.duration(
          context,
          AppMotion.settle(AppMotion.slowSpatial),
        ),
        curve: AppMotion.curve(AppMotion.slowSpatial),
        builder: (context, v, _) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: v.clamp(0.0, 1.0),
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [hue.base(b), hue.light(b)]),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }
}
