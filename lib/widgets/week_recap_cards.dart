import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../habits/habit_book.dart';
import '../habits/habit_dates.dart';
import '../habits/habit_hue.dart';
import '../habits/habit_insights.dart';
import '../habits/habit_words.dart' show unbroken;
import '../home/week_recap.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/date_format.dart';
import '../utils/finance_utils.dart';

/// The look back at last week: up to three cards to swipe (everything, habits,
/// money), each the week as seven stacks of blocks that grow as the card
/// arrives. A card with nothing to show is left out.
class WeekRecapCards extends StatefulWidget {
  final WeekRecap recap;
  final HabitBook? book;
  final VoidCallback onHide;

  const WeekRecapCards({
    super.key,
    required this.recap,
    required this.book,
    required this.onHide,
  });

  @override
  State<WeekRecapCards> createState() => _WeekRecapCardsState();
}

const _gap = 10.0;
const _chart = 158.0;

class _WeekRecapCardsState extends State<WeekRecapCards> {
  PageController? _pages;
  double _fraction = 0;
  int _at = 0;
  final _seen = {0};

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  /// [width] of the block the cards sit in. The next card always peeks in.
  PageController _controller(double width) {
    final card = math.min(width - 32, 340.0);
    final fraction = math.min(1.0, (card + _gap) / width);
    if (_pages == null || fraction != _fraction) {
      final old = _pages;
      _fraction = fraction;
      _pages = PageController(viewportFraction: fraction, initialPage: _at);
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
    return _pages!;
  }

  bool _scrolled(ScrollNotification n, int count) {
    final m = n.metrics;
    if (m.axis != Axis.horizontal || m is! PageMetrics) return false;
    final end = m.maxScrollExtent;
    final at = end <= 0 ? 0 : (m.pixels / end * (count - 1)).round();
    final page = at.clamp(0, count - 1);
    if (page != _at || !_seen.contains(page)) {
      setState(() {
        _at = page;
        _seen.add(page);
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = widget.recap;
    final cards = <Widget Function(bool shown)>[
      if (WeekRecap.biggestOf(r.doneByDay) != null)
        (shown) => _EverythingCard(recap: r, shown: shown),
      if (r.habitsDone > 0)
        (shown) => _HabitsCard(recap: r, book: widget.book!, shown: shown),
      if (r.spent > 0) (shown) => _MoneyCard(recap: r, shown: shown),
    ];
    // Two lines of title and two of legend, at whatever size the text is.
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final height = 38 + _chart + 40 + 24 + 62 * scale + 42 * scale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                header: true,
                child: Text('Last week', style: AppType.label(c.fg)),
              ),
            ),
            IconButton(
              tooltip: 'Hide until next week',
              onPressed: widget.onHide,
              icon: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c.border),
                ),
                child: Icon(Icons.close_rounded, size: 16, color: c.muted),
              ),
            ),
          ],
        ),
        SizedBox(
          height: height,
          child: cards.length == 1
              ? cards.single(true)
              : LayoutBuilder(
                  builder: (context, box) {
                    final pages = _controller(box.maxWidth);
                    return NotificationListener<ScrollNotification>(
                      onNotification: (n) => _scrolled(n, cards.length),
                      child: ScrollConfiguration(
                        // A mouse can swipe too.
                        behavior: ScrollConfiguration.of(context).copyWith(
                          scrollbars: false,
                          dragDevices: PointerDeviceKind.values.toSet(),
                        ),
                        child: PageView.builder(
                          key: ValueKey(_fraction),
                          controller: pages,
                          padEnds: false,
                          clipBehavior: Clip.none,
                          itemCount: cards.length,
                          itemBuilder: (context, i) => Padding(
                            padding: const EdgeInsets.only(right: _gap),
                            // On a wide screen the next ones are in full view.
                            child: cards[i](
                              _seen.contains(i) || i + 1 <= 1 / _fraction,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (cards.length > 1) ...[
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < cards.length; i++)
                  AnimatedContainer(
                    duration: AppMotion.duration(context, AppMotion.base),
                    curve: AppMotion.effects,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _at ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _at ? c.fg : c.fg.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The look the three share: title, seven stacks over their letters, legend.
class _WeekCard extends StatelessWidget {
  final InlineSpan title;
  final List<List<Widget>> stacks;

  /// The day picked out under its stack.
  final int? marked;
  final List<Widget> legend;
  final bool shown;
  final String semantics;

  const _WeekCard({
    required this.title,
    required this.stacks,
    this.marked,
    required this.legend,
    required this.shown,
    required this.semantics,
  });

  static Color word(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(context.colors.accent, Colors.white, 0.42)!
      : context.colors.accent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = Theme.of(context).brightness;
    final dark = b == Brightness.dark;
    final mark = word(context);
    return Semantics(
      container: true,
      label: semantics,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        decoration: BoxDecoration(
          // A breath of violet sets it apart from the day's own cards.
          color: dark
              ? Color.lerp(c.listBg, HabitHue.violet.base(b), 0.1)
              : c.surface,
          borderRadius: BorderRadius.circular(18),
          border: dark ? null : Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppType.t22,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                height: 1.27,
                color: c.fg,
              ),
            ),
            const Spacer(),
            SizedBox(
              height: _chart,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++) ...[
                    if (i > 0) const SizedBox(width: 7),
                    Expanded(
                      child: _Grow(shown: shown, day: i, blocks: stacks[i]),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < 7; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: Container(
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == marked ? mark : null,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        weekdayName(WeekStart.orderedDays()[i])[0],
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: AppType.t12,
                          fontWeight: i == marked
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: i == marked
                              ? AppColors.readableOn(mark)
                              : c.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: legend.length > 1
                  ? WrapAlignment.spaceBetween
                  : WrapAlignment.start,
              spacing: 12,
              runSpacing: 4,
              children: legend,
            ),
          ],
        ),
      ),
    );
  }
}

/// One day's stack, rising from the floor a beat after the day before it.
class _Grow extends StatefulWidget {
  final bool shown;
  final int day;
  final List<Widget> blocks;

  const _Grow({required this.shown, required this.day, required this.blocks});

  @override
  State<_Grow> createState() => _GrowState();
}

class _GrowState extends State<_Grow> with SingleTickerProviderStateMixin {
  static const _stagger = 45;
  late final _rise = AppMotion.settle(AppMotion.defaultSpatial);
  late final _run = AnimationController(
    vsync: this,
    duration: _rise + Duration(milliseconds: _stagger * widget.day),
  );
  late final _height = CurvedAnimation(
    parent: _run,
    curve: Interval(
      _stagger * widget.day / _run.duration!.inMilliseconds,
      1,
      curve: AppMotion.curve(AppMotion.defaultSpatial),
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(_Grow old) {
    super.didUpdateWidget(old);
    _start();
  }

  void _start() {
    if (!widget.shown || _run.isCompleted || _run.isAnimating) return;
    MediaQuery.disableAnimationsOf(context) ? _run.value = 1 : _run.forward();
  }

  @override
  void dispose() {
    _height.dispose();
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _height,
    builder: (context, child) => ClipRect(
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: _height.value.clamp(0.0, 1.0),
        child: child,
      ),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, block) in widget.blocks.indexed) ...[
          if (i > 0) const SizedBox(height: 3),
          block,
        ],
      ],
    ),
  );
}

class _Block extends StatelessWidget {
  final HabitHue hue;
  final double height;

  const _Block(this.hue, this.height);

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      gradient: hue.lit(Theme.of(context).brightness),
      borderRadius: BorderRadius.circular(
        math.min(height < 30 ? 5 : 9, height / 2),
      ),
    ),
  );
}

/// "■ 19 habits".
class _Key extends StatelessWidget {
  final HabitHue hue;
  final InlineSpan amount;
  final String what;

  const _Key(this.hue, this.amount, this.what);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            gradient: hue.lit(Theme.of(context).brightness),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  style: TextStyle(color: c.fg, fontWeight: FontWeight.w600),
                  children: [amount],
                ),
                TextSpan(text: ' $what'),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
          ),
        ),
      ],
    );
  }
}

class _EverythingCard extends StatelessWidget {
  final WeekRecap recap;
  final bool shown;

  const _EverythingCard({required this.recap, required this.shown});

  @override
  Widget build(BuildContext context) {
    final r = recap;
    final big = WeekRecap.biggestOf(r.doneByDay)!;
    final most = r.doneByDay[big];
    // A block is one thing done, thinner in a busy week; past 24 in a day,
    // where they would be slivers, a few share one.
    final per = (most / 24).ceil();
    int blocks(int n) => (n / per).ceil();
    final tallest = [
      for (var i = 0; i < 7; i++)
        blocks(r.habitsByDay[i]) +
            blocks(r.tasksByDay[i]) +
            blocks(r.notesByDay[i]),
    ].reduce(math.max);
    final height = math.min(22.0, (_chart + 3) / tallest - 3);
    String n(int v, String one) => v == 1 ? one : '${one}s';
    final day = weekdayName(WeekStart.orderedDays()[big]);
    final parts = [
      (HabitHue.violet, r.habitsDone, 'habit', r.habitsByDay),
      (HabitHue.lime, r.tasks, 'task', r.tasksByDay),
      (HabitHue.teal, r.notes, 'note', r.notesByDay),
    ];
    return _WeekCard(
      shown: shown,
      semantics:
          '$day was your biggest day. ${[for (final (_, v, what, _) in parts)
            if (v > 0) '$v ${n(v, what)}'].join(', ')}',
      title: TextSpan(
        children: [
          TextSpan(
            text: day,
            style: TextStyle(color: _WeekCard.word(context)),
          ),
          TextSpan(text: ' was ${unbroken('your biggest day.')}'),
        ],
      ),
      marked: big,
      stacks: [
        for (var i = 0; i < 7; i++)
          [
            for (final (hue, _, _, days) in parts.reversed)
              for (var k = 0; k < blocks(days[i]); k++) _Block(hue, height),
          ],
      ],
      legend: [
        for (final (hue, v, what, _) in parts)
          if (v > 0) _Key(hue, TextSpan(text: '$v'), n(v, what)),
      ],
    );
  }
}

class _HabitsCard extends StatelessWidget {
  final WeekRecap recap;
  final HabitBook book;
  final bool shown;

  const _HabitsCard({
    required this.recap,
    required this.book,
    required this.shown,
  });

  /// More rows than colours would say less, not more.
  static const _most = 5;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ranked = [...recap.habits]..sort((a, b) => b.done.compareTo(a.done));
    final keep = ranked.where((h) => h.done > 0).take(_most).toSet();
    final habits = recap.habits.where(keep.contains).toList();
    final height = math.min(40.0, (_chart + 3) / habits.length - 3);
    final words = habitWeekWords(recap.habits);

    Widget cell(HabitHue hue, bool? day) => switch (day) {
      true => _Block(hue, height),
      false => Container(
        height: height,
        decoration: BoxDecoration(
          color: dark
              ? Colors.black.withValues(alpha: 0.34)
              : c.fg.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(math.min(9, height / 2)),
        ),
      ),
      // Nothing was asked of this day.
      null => SizedBox(
        height: height,
        child: Center(
          child: Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.fg.withValues(alpha: 0.2),
            ),
          ),
        ),
      ),
    };

    return _WeekCard(
      shown: shown,
      semantics:
          '${words.lit}${words.after} ${[for (final h in habits) '${h.habit.name}, ${h.done} ${h.done == 1 ? 'day' : 'days'}'].join('. ')}',
      title: TextSpan(
        children: [
          TextSpan(
            text: words.lit,
            style: TextStyle(color: _WeekCard.word(context)),
          ),
          TextSpan(text: words.after),
        ],
      ),
      stacks: [
        for (var i = 0; i < 7; i++)
          [
            for (final h in habits.reversed)
              cell(book.hueOf(h.habit), h.days[i]),
          ],
      ],
      legend: [
        for (final h in habits)
          _Key(
            book.hueOf(h.habit),
            TextSpan(text: '${h.done}'),
            shortHabitName(h.habit.name),
          ),
      ],
    );
  }
}

class _MoneyCard extends StatelessWidget {
  final WeekRecap recap;
  final bool shown;

  const _MoneyCard({required this.recap, required this.shown});

  @override
  Widget build(BuildContext context) {
    final days = recap.spentByDay;
    final big = WeekRecap.biggestOf(days)!;
    final block = moneyBlock(days[big]);
    final day = weekdayName(WeekStart.orderedDays()[big]);
    final after = days.where((d) => d > 0).length == 1
        ? 'all on $day.'
        : 'most on $day.';
    const height = 13.0;

    List<Widget> stack(int spent) {
      final rest = spent % block;
      return [
        if (rest > 0) _Block(HabitHue.teal, math.max(4, height * rest / block)),
        for (var k = 0; k < spent ~/ block; k++)
          const _Block(HabitHue.teal, height),
      ];
    }

    return _WeekCard(
      shown: shown,
      semantics:
          '${formatWholeAmount(recap.spent, recap.currency)} spent, $after',
      title: TextSpan(
        children: [
          ...wholeMoneySpans(
            recap.spent,
            recap.currency,
            TextStyle(color: _WeekCard.word(context)),
          ),
          TextSpan(text: ' spent, ${unbroken(after)}'),
        ],
      ),
      marked: big,
      stacks: [for (final d in days) stack(d)],
      legend: [
        _Key(
          HabitHue.teal,
          TextSpan(children: wholeMoneySpans(block, recap.currency, null)),
          'a block',
        ),
      ],
    );
  }
}
