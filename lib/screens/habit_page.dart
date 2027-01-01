import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../habits/automaticity_math.dart';
import '../habits/goal.dart';
import '../habits/habit.dart';
import '../habits/habit_book.dart';
import '../habits/habit_dates.dart';
import '../habits/habit_words.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/date_format.dart';
import '../widgets/habits_card.dart' show HabitRing;
import '../widgets/home_day.dart' show PaceRing;

/// One habit: its plan, today, how it is going, and every day of it. Any
/// past day can be put right from the map.
class HabitPage extends StatefulWidget {
  final Habit habit;
  final HabitBook book;

  /// Fires whenever any habit changed, here or elsewhere.
  final Listenable changes;

  /// Epoch day, read on every build: the page can stay open past midnight.
  final int Function() today;

  /// The tab it was opened from, named on the way back.
  final String from;

  /// Every change goes through here, so it is saved and seen everywhere.
  final void Function(void Function(HabitBook book) change) change;

  /// The main button: done, one more, or not done after all.
  final VoidCallback onTick;
  final VoidCallback onEdit;
  final ValueChanged<int> onAnswer;

  const HabitPage({
    super.key,
    required this.habit,
    required this.book,
    required this.changes,
    required this.today,
    required this.from,
    required this.change,
    required this.onTick,
    required this.onEdit,
    required this.onAnswer,
  });

  @override
  State<HabitPage> createState() => _HabitPageState();
}

const _notesShown = 5;

String _shortMonth(DateTime d) => monthName(d.month).substring(0, 3);

String _shortDay(DateTime d) => weekdayName(d.weekday).substring(0, 3);

class _HabitPageState extends State<HabitPage> {
  bool _allNotes = false;

  Habit get _habit => widget.habit;

  @override
  void initState() {
    super.initState();
    widget.changes.addListener(_changed);
  }

  @override
  void dispose() {
    widget.changes.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    // Deleted from its own edit sheet: nothing left to show.
    if (_habit.isDeleted) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {});
  }

  /// On a day the habit is still waiting for, the question waits too, so it
  /// never competes with the Done button.
  bool _asks(int today) =>
      _habit.isCheckDue(today) &&
      (_habit.isDoneOn(today) || !_habit.isScheduledOn(today));

  Future<void> _openDay(int day) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.panel),
      ),
    ),
    builder: (_) => _DaySheet(
      habit: _habit,
      day: day,
      today: widget.today(),
      change: widget.change,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = widget.today();
    final goals = widget.book.goals
        .where((g) => g.habitId == _habit.id)
        .toList();
    final notes =
        _habit.days.entries.where((e) => e.value.note.isNotEmpty).toList()
          ..sort((a, b) => b.key.compareTo(a.key));
    final shown = _allNotes ? notes : notes.take(_notesShown).toList();
    return Scaffold(
      backgroundColor: c.listBg,
      // The page scrolls on behind the question, which also lifts any
      // snackbar above itself.
      extendBody: true,
      bottomNavigationBar: _QuestionDock(
        asking: _asks(today),
        onAnswer: widget.onAnswer,
        onLater: () =>
            widget.change((book) => book.putOffCheck(_habit, widget.today())),
      ),
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            // Its own context, so the padding counts the question's height.
            child: Builder(
              builder: (context) => ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  40 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _bar(context),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      HabitRing(habit: _habit, today: today, size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            _habit.name,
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
                    ],
                  ),
                  const SizedBox(height: 14),
                  _plan(context),
                  const SizedBox(height: 18),
                  _todayButtons(context, today),
                  const SizedBox(height: 22),
                  _stats(context, today),
                  const SizedBox(height: 28),
                  _DayMap(habit: _habit, today: today, onDay: _openDay),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    const _Label('Notes'),
                    const SizedBox(height: 4),
                    for (final (i, e) in shown.indexed)
                      _NoteRow(
                        day: dateOfEpochDay(e.key),
                        text: e.value.note,
                        line: i > 0,
                        onTap: () => _openDay(e.key),
                      ),
                    if (notes.length > shown.length)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => setState(() => _allNotes = true),
                          style: TextButton.styleFrom(
                            foregroundColor: c.muted,
                            padding: EdgeInsets.zero,
                          ),
                          child: Text('All ${notes.length} notes'),
                        ),
                      ),
                  ],
                  if (goals.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _Label(goals.length == 1 ? 'Moves a goal' : 'Moves goals'),
                    for (final g in goals) ...[
                      const SizedBox(height: 10),
                      _GoalPanel(goal: g, today: today),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Back to ${widget.from}',
            excludeSemantics: true,
            onTap: () => Navigator.of(context).pop(),
            child: InkWell(
              onTap: () => Navigator.of(context).pop(),
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chevron_left_rounded, size: 24, color: c.muted),
                    const SizedBox(width: 2),
                    Text(
                      widget.from,
                      style: TextStyle(fontSize: AppType.t15, color: c.muted),
                    ),
                    const SizedBox(width: 10),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Edit habit',
            onPressed: widget.onEdit,
            icon: Icon(Icons.edit_outlined, size: 20, color: c.fg),
            style: IconButton.styleFrom(
              minimumSize: const Size(44, 44),
              shape: RoundedRectangleBorder(
                side: BorderSide(color: c.border),
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "After dinner, I will read 10 pages at 9:30 PM, every day." Tapping it
  /// edits it.
  Widget _plan(BuildContext context) {
    final c = context.colors;
    final h = _habit;
    final cue = h.cue.trim();
    final lead = cueLead(cue);
    final time = h.remindTimes.map(clockWords).nonNulls.firstOrNull;
    final ink = TextStyle(color: c.fg);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onEdit,
        child: Text.rich(
          TextSpan(
            children: [
              if (cue.isNotEmpty) ...[
                if (lead.isNotEmpty) TextSpan(text: lead),
                TextSpan(
                  text: lead.isEmpty ? upperFirst(cue) : cue,
                  style: ink,
                ),
                const TextSpan(text: ', I will '),
              ] else
                const TextSpan(text: 'I will '),
              TextSpan(text: lowerFirst(h.name), style: ink),
              if (h.isCounted) ...[
                const TextSpan(text: ', '),
                TextSpan(text: '${h.goal} ${h.unit}'.trim(), style: ink),
              ],
              if (time != null) ...[
                const TextSpan(text: ' at '),
                TextSpan(text: time, style: ink),
              ],
              const TextSpan(text: ', '),
              TextSpan(
                text: frequencyWords(
                  h.frequency,
                  customDays: h.customDays,
                  timesPerWeek: h.timesPerWeek,
                ),
                style: ink,
              ),
              const TextSpan(text: '.'),
            ],
          ),
          style: TextStyle(fontSize: AppType.t15, height: 1.5, color: c.muted),
        ),
      ),
    );
  }

  Widget _todayButtons(BuildContext context, int today) {
    final c = context.colors;
    final h = _habit;
    final done = h.isDoneOn(today);
    final rested = h.days[today]?.skipped ?? false;
    final counting = h.isCounted && !done;
    final outlined = OutlinedButton.styleFrom(
      foregroundColor: c.fg,
      side: BorderSide(color: c.border),
      minimumSize: const Size(0, 44),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (done)
          OutlinedButton.icon(
            onPressed: () {
              HapticFeedback.selectionClick();
              widget.onTick();
            },
            style: outlined,
            icon: Icon(Icons.check_rounded, size: 18, color: c.accent),
            label: const Text('Done for today'),
          )
        else
          FilledButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.onTick();
            },
            style: FilledButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: c.onAccent,
              minimumSize: const Size(0, 44),
            ),
            icon: Icon(
              counting ? Icons.add_rounded : Icons.check_rounded,
              size: 18,
            ),
            label: Text(counting ? 'One more' : 'Done today'),
          ),
        // A day off only means something on a day that asked for it.
        if (!done && !h.isWeekly && h.onSchedule(today))
          OutlinedButton.icon(
            onPressed: () {
              HapticFeedback.selectionClick();
              widget.change((book) => book.toggleSkip(h, today));
            },
            style: outlined,
            icon: rested
                ? Icon(Icons.check_rounded, size: 18, color: c.muted)
                : null,
            label: Text(rested ? 'Resting today' : 'Rest today'),
          ),
        if (counting && !rested)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              amountWords(h, today),
              style: TextStyle(
                fontSize: AppType.t13_5,
                color: c.muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
      ],
    );
  }

  Widget _stats(BuildContext context, int today) {
    final h = _habit;
    final month = monthScore(h, today);
    final unit = h.isWeekly ? 'week' : 'day';
    final stats = [
      ('${h.streak(today)}', '$unit streak'),
      ('${h.bestRun(today)}', 'personal best'),
      // Days a week have no fixed days to miss, so they are only counted.
      if (h.isWeekly)
        (
          '${month.done}',
          month.done == 1 ? 'day this month' : 'days this month',
        )
      else
        (
          month.due == 0 ? '–' : '${(month.done / month.due * 100).round()}%',
          'this month',
        ),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (value, label)) in stats.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _Stat(value: value, label: label),
            ),
          ],
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text.toUpperCase(),
      semanticsLabel: text,
      style: TextStyle(
        fontSize: AppType.t11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.9,
        color: context.colors.muted,
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const _Panel({required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(AppRadius.panel),
    ),
    child: child,
  );
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: _Panel(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: AppType.t22,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: c.fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: AppType.t12, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Brings the question up from the bottom edge a moment after it is due, and
/// takes it away again. The page behind stays usable.
class _QuestionDock extends StatefulWidget {
  final bool asking;
  final ValueChanged<int> onAnswer;
  final VoidCallback onLater;

  const _QuestionDock({
    required this.asking,
    required this.onAnswer,
    required this.onLater,
  });

  @override
  State<_QuestionDock> createState() => _QuestionDockState();
}

class _QuestionDockState extends State<_QuestionDock>
    with SingleTickerProviderStateMixin {
  /// Long enough for the page, or the tick, to land first.
  static const _wait = Duration(milliseconds: 500);

  late final _up = AnimationController(vsync: this);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.asking) _timer = Timer(_wait, _show);
  }

  @override
  void didUpdateWidget(_QuestionDock old) {
    super.didUpdateWidget(old);
    if (widget.asking == old.asking) return;
    _timer?.cancel();
    if (widget.asking) {
      _timer = Timer(_wait, _show);
    } else {
      _up.animateTo(
        0,
        duration: AppMotion.duration(context, AppMotion.base),
        curve: AppMotion.accelerate,
      );
    }
  }

  void _show() => _up.animateTo(
    1,
    duration: AppMotion.duration(
      context,
      AppMotion.settle(AppMotion.standardFastSpatial),
    ),
    curve: AppMotion.curve(AppMotion.standardFastSpatial),
  );

  @override
  void dispose() {
    _timer?.cancel();
    _up.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _up,
    builder: (context, child) => _up.value == 0
        ? const SizedBox.shrink()
        // Only the part above the edge takes up room; the rest hangs below.
        : Stack(
            clipBehavior: Clip.none,
            children: [
              // The whole screen, not just the card's strip.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: MediaQuery.sizeOf(context).height,
                child: _Dim(amount: _up.value.clamp(0, 1)),
              ),
              Align(
                alignment: Alignment.topCenter,
                heightFactor: _up.value,
                child: child,
              ),
            ],
          ),
    child: IgnorePointer(
      ignoring: !widget.asking,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _Question(onAnswer: widget.onAnswer, onLater: widget.onLater),
        ),
      ),
    ),
  );
}

/// Darkens the page towards the question. Touches pass through it.
class _Dim extends StatelessWidget {
  final double amount;

  const _Dim({required this.amount});

  @override
  Widget build(BuildContext context) {
    final dark =
        ThemeData.estimateBrightnessForColor(context.colors.listBg) ==
        Brightness.dark;
    final strength = amount * (dark ? 1 : 0.55);
    Color shade(double a) => Colors.black.withValues(alpha: a * strength);
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [shade(0.15), shade(0.4), shade(0.75)],
            stops: const [0, 0.5, 1],
          ),
        ),
      ),
    );
  }
}

/// "Do you do this without having to remember?", 1 to 7. It asks every two
/// weeks and leaves once answered, or until tomorrow with the X.
class _Question extends StatelessWidget {
  final ValueChanged<int> onAnswer;
  final VoidCallback onLater;

  const _Question({required this.onAnswer, required this.onLater});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ends = TextStyle(fontSize: AppType.t12, color: c.muted);
    final question = Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        liveRegion: true,
        child: Text(
          'Do you do this without having to remember?',
          style: TextStyle(
            fontSize: AppType.t15,
            fontWeight: FontWeight.w500,
            color: c.fg,
          ),
        ),
      ),
    );
    final later = IconButton(
      tooltip: 'Not now',
      onPressed: onLater,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      icon: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: c.border),
        ),
        child: Icon(Icons.close_rounded, size: 16, color: c.muted),
      ),
    );
    return Container(
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(AppRadius.panel),
        // The dock's shadow (lib/widgets/mobile_nav.dart).
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The X is 28 in a 44 px target, so the row runs 8 px further out to
          // line its circle up with the numbers.
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: question),
                const SizedBox(width: 8),
                later,
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                Row(
                  children: [
                    for (
                      var n = AutomaticityMath.minScore;
                      n <= AutomaticityMath.maxScore;
                      n++
                    ) ...[
                      if (n > AutomaticityMath.minScore)
                        const SizedBox(width: 6),
                      Expanded(
                        child: Semantics(
                          button: true,
                          label: '$n of ${AutomaticityMath.maxScore}',
                          excludeSemantics: true,
                          onTap: () => onAnswer(n),
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              onAnswer(n);
                            },
                            borderRadius: BorderRadius.circular(AppRadius.card),
                            child: Container(
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                border: Border.all(color: c.border),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.card,
                                ),
                              ),
                              child: Text(
                                '$n',
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                  fontSize: AppType.t15,
                                  fontWeight: FontWeight.w500,
                                  color: c.fg,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Text('Not at all', style: ends)),
                    Text('Completely', style: ends),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Every day as a square, a column a week: the first 90 days, then the last
/// six months. Tapping one opens that day.
class _DayMap extends StatelessWidget {
  final Habit habit;
  final int today;
  final ValueChanged<int> onDay;

  const _DayMap({
    required this.habit,
    required this.today,
    required this.onDay,
  });

  static const _gap = 3.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final began = WeekStart.ofEpoch(habit.createdAt);
    final young = today < began + 13 * 7;
    final weeks = young ? 13 : 26;
    final start = young ? began : WeekStart.ofEpoch(today) - (weeks - 1) * 7;
    final marks = dayMarks(habit, start, weeks * 7, today);

    Color? fill(HabitMark m) => switch (m) {
      HabitMark.done => c.accent,
      HabitMark.repaired => Color.lerp(c.listBg, c.accent, 0.45),
      HabitMark.missed => c.fg.withValues(alpha: 0.16),
      HabitMark.rest => c.fg.withValues(alpha: 0.05),
      HabitMark.open || HabitMark.future => null,
    };
    String words(HabitMark m) => switch (m) {
      HabitMark.done => 'done',
      HabitMark.repaired => 'missed, then repaired',
      HabitMark.missed => 'missed',
      HabitMark.rest => 'nothing due',
      HabitMark.open || HabitMark.future => 'open',
    };

    // A month is named over the week its 1st falls in; the first column
    // takes its own month when there is room before the next.
    final months = <int, String>{};
    for (var w = 0; w < weeks; w++) {
      final last = dateOfEpochDay(start + w * 7 + 6);
      if (last.day <= 7) months[w] = _shortMonth(last);
    }
    final room = young ? 2 : 3;
    if (!months.keys.any((w) => w < room)) {
      months[0] = _shortMonth(dateOfEpochDay(start));
    }
    // Nor one that would run off the right edge.
    months.removeWhere((w, _) => w > weeks - (young ? 1 : 2));

    final present = {
      for (final (i, m) in marks.indexed)
        if (start + i >= habit.createdAt) m,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Two lines when one can't hold both.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            _Label(young ? 'First 90 days' : 'Last six months'),
            Text(
              'Tap a day to fix it',
              style: TextStyle(fontSize: AppType.t12, color: c.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final cell = (box.maxWidth - _gap * (weeks - 1)) / weeks;
            final height = math.min(22.0, math.max(cell, 14.0));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    height: 16,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final e in months.entries)
                          Positioned(
                            left: e.key * (cell + _gap),
                            child: Text(
                              e.value,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontSize: AppType.t12,
                                height: 1.2,
                                color: c.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                for (var row = 0; row < 7; row++)
                  Row(
                    children: [
                      for (var w = 0; w < weeks; w++)
                        _cell(
                          context,
                          day: start + w * 7 + row,
                          mark: marks[w * 7 + row],
                          width: cell + (w < weeks - 1 ? _gap : 0),
                          height: height + _gap,
                          right: w < weeks - 1 ? _gap : 0,
                          fill: fill,
                          words: words,
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final (m, name) in const [
                (HabitMark.done, 'Done'),
                (HabitMark.repaired, 'Repaired'),
                (HabitMark.missed, 'Missed'),
              ])
                if (present.contains(m))
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: fill(m),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        name,
                        style: TextStyle(fontSize: AppType.t12, color: c.muted),
                      ),
                    ],
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(
    BuildContext context, {
    required int day,
    required HabitMark mark,
    required double width,
    required double height,
    required double right,
    required Color? Function(HabitMark) fill,
    required String Function(HabitMark) words,
  }) {
    final c = context.colors;
    final box = SizedBox(
      width: width,
      height: height,
      child: Padding(
        padding: EdgeInsets.only(right: right, bottom: _gap),
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.effectsDuration),
          curve: AppMotion.effects,
          decoration: BoxDecoration(
            color: day < habit.createdAt && mark != HabitMark.done
                ? null
                : fill(mark),
            borderRadius: BorderRadius.circular(width < 20 ? 3 : 5),
            border: day == today
                ? Border.all(color: c.accent, width: 2)
                : mark == HabitMark.future
                ? Border.all(color: c.border.withValues(alpha: 0.7))
                : null,
          ),
        ),
      ),
    );
    if (day > today) return ExcludeSemantics(child: box);
    final d = dateOfEpochDay(day);
    return Semantics(
      button: true,
      label: '${_shortDay(d)}, ${_shortMonth(d)} ${d.day}, ${words(mark)}',
      onTap: () => onDay(day),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onDay(day),
        child: box,
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  final DateTime day;
  final String text;
  final bool line;
  final VoidCallback onTap;

  const _NoteRow({
    required this.day,
    required this.text,
    required this.line,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: line ? Border(top: BorderSide(color: c.border)) : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 58),
                child: Text(
                  '${_shortMonth(day)} ${day.day}',
                  style: TextStyle(fontSize: AppType.t12, color: c.muted),
                ),
              ),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: AppType.t15,
                    height: 1.35,
                    color: c.fg,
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

class _GoalPanel extends StatelessWidget {
  final Goal goal;
  final int today;

  const _GoalPanel({required this.goal, required this.today});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = goalWords(goal, today);
    final steps = goal.milestones;
    final progress = goal.tracking == GoalTracking.metric || steps.isEmpty
        ? goal.progress
        : steps.where((m) => m.isDone).length / steps.length;
    return MergeSemantics(
      child: _Panel(
        child: Row(
          children: [
            PaceRing(
              progress: progress,
              color: c.income,
              track: c.border,
              size: 40,
            ),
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
                            style: w.late ? TextStyle(color: c.warning) : null,
                          ),
                        ],
                        if (w.left.isNotEmpty) TextSpan(text: ' · ${w.left}'),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: AppType.t12,
                      color: c.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One day put right: done, rested or not done, how much of it, and a line
/// about it. Every tap is saved as it is made.
class _DaySheet extends StatefulWidget {
  final Habit habit;
  final int day;
  final int today;
  final void Function(void Function(HabitBook book) change) change;

  const _DaySheet({
    required this.habit,
    required this.day,
    required this.today,
    required this.change,
  });

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late final _note = TextEditingController(
    text: widget.habit.days[widget.day]?.note,
  );

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _saveNote() {
    final day = widget.habit.days[widget.day];
    if (day == null || day.note == _note.text.trim()) return;
    widget.change((b) => b.setNote(widget.habit, widget.day, _note.text));
  }

  void _set(void Function(HabitBook book) change) {
    HapticFeedback.selectionClick();
    // First, so the words survive the day changing under them.
    _saveNote();
    setState(() => widget.change(change));
    _saveNote();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = widget.habit;
    final day = widget.day;
    final entry = h.days[day];
    final done = h.isDoneOn(day);
    final rested = entry?.skipped ?? false;
    final amount = h.amountOn(day);
    final date = dateOfEpochDay(day);
    final choices = [
      ('Done', done, (HabitBook b) => b.markDone(h, day)),
      if (!h.isWeekly && (rested || h.onSchedule(day)))
        (
          'Rest',
          rested,
          (HabitBook b) {
            if (!rested) b.toggleSkip(h, day);
          },
        ),
      ('Not done', !done && !rested, (HabitBook b) => b.clearDay(h, day)),
    ];
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _saveNote();
      },
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 +
              MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                day == widget.today
                    ? 'Today'
                    : '${weekdayName(date.weekday)}, '
                          '${_shortMonth(date)} ${date.day}',
                style: TextStyle(
                  fontSize: AppType.t22,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: c.fg,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final (i, (label, on, set)) in choices.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _Choice(
                      label: label,
                      on: on,
                      onTap: on ? null : () => _set(set),
                    ),
                  ),
                ],
              ],
            ),
            if (h.isCounted && !rested) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      amountWords(h, day),
                      style: TextStyle(fontSize: AppType.t15, color: c.fg),
                    ),
                  ),
                  for (final (icon, by, tip) in const [
                    (Icons.remove_rounded, -1, 'One fewer'),
                    (Icons.add_rounded, 1, 'One more'),
                  ])
                    IconButton(
                      tooltip: tip,
                      onPressed: amount + by < 0
                          ? null
                          : () => _set((b) => b.step(h, day, by)),
                      icon: Icon(icon, size: 20),
                      color: c.fg,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                    ),
                ],
              ),
            ],
            // A day with nothing on it has nowhere to keep a line.
            if (entry != null) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _note,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                onTapOutside: (_) => FocusScope.of(context).unfocus(),
                cursorColor: c.accent,
                style: TextStyle(fontSize: AppType.t15, color: c.fg),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Add a note',
                  hintStyle: TextStyle(fontSize: AppType.t15, color: c.muted),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: c.border),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: c.accent, width: 2),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;

  const _Choice({required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.effectsDuration),
          curve: AppMotion.effects,
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: on ? c.accent : c.accent.withValues(alpha: 0),
            border: Border.all(color: on ? c.accent : c.border),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppType.t13_5,
              fontWeight: FontWeight.w500,
              color: on ? c.onAccent : c.fg,
            ),
          ),
        ),
      ),
    );
  }
}
