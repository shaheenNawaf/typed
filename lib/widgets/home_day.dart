import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../home/today_plan.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/cutoff.dart';
import '../utils/date_format.dart';
import '../utils/finance_utils.dart';
import 'home_modules.dart' show dueLabel;
import 'land_glow.dart';
import 'swipe_row.dart';
import 'task_row.dart';

// The locked Home (docs/VISUAL-IDENTITY.md, section 7): the day's title, the
// money line, the now line, the Up next card, and the day in four sections
// that tidy themselves. Nothing here needs a tap just to stay readable.

const _fallback = ['Roboto', 'Noto Sans', 'sans-serif'];

// ── title ──────────────────────────────────────────────────────────────────

/// "Thursday", with "DECEMBER" quietly on the right.
class HomeDayTitle extends StatelessWidget {
  final DateTime now;

  const HomeDayTitle({super.key, required this.now});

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
                weekdayName(now.weekday),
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
          Text(
            monthName(now.month).toUpperCase(),
            style: TextStyle(
              fontSize: AppType.t11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.9,
              color: c.muted,
            ),
          ),
        ],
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
  final _openDone = <TodayGroup>{};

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
    final children = <Widget>[_NowLine(now: now, next: next)];
    final hasAnything =
        all.isNotEmpty || widget.doneToday.isNotEmpty || _lingering.isNotEmpty;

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
      if (rows.isEmpty && done.isEmpty) continue;
      children.add(_label(context, label, icon, open.length));
      for (var i = 0; i < rows.length; i++) {
        final (item, lingering) = rows[i];
        children.add(
          _TimelineRow(
            key: ValueKey('row-${item.key}'),
            item: item,
            now: now,
            done: lingering,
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
      if (done.isNotEmpty) {
        final expanded = _openDone.contains(group);
        children.add(
          TaskCompletedToggle(
            count: done.length,
            expanded: expanded,
            names: [for (final d in done.reversed) d.text],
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
        }
      }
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

    return AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.settle(AppMotion.standardFastSpatial),
      curve: AppMotion.curve(AppMotion.standardFastSpatial),
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _label(BuildContext context, String text, IconData icon, int? n) {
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
          if (n != null && n > 0) ...[
            const SizedBox(width: 6),
            _CountChip(n: n),
          ],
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
          color: c.fg.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Text(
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
  final TodayItem? next;

  const _NowLine({required this.now, required this.next});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final time = '$h:${now.minute.toString().padLeft(2, '0')}';
    final free = next == null
        ? 'Nothing else timed today'
        : 'Free until ${next!.timeLabel}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 4, 0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: Text(
              time,
              style: TextStyle(
                fontSize: AppType.t12,
                fontWeight: FontWeight.w600,
                color: c.onAccent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 10),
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
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
                    TextSpan(text: ' · ${item.timeLabel} · ${item.note.title}'),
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
class _TimelineRow extends StatefulWidget {
  final TodayItem item;
  final DateTime now;
  final bool done;
  final bool bell;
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
    required this.onTick,
    required this.onSwipeDone,
    required this.onTomorrow,
    required this.onOpen,
    required this.onGone,
  });

  @override
  State<_TimelineRow> createState() => _TimelineRowState();
}

class _TimelineRowState extends State<_TimelineRow>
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
  void didUpdateWidget(_TimelineRow old) {
    super.didUpdateWidget(old);
    if (widget.done && !old.done) _scheduleLeave();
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
  Widget build(BuildContext context) {
    final c = context.colors;
    final item = widget.item;
    final overdue = item.standing == TaskStanding.overdue;
    final meta = overdue
        ? 'Due ${dueLabel(item.when!.day, widget.now)} · ${item.note.title}'
        : item.timeLabel.isNotEmpty
        ? item.timeLabel
        : item.note.title;
    final done = widget.done;
    // Only the text opens the task: the check stays its own button (an
    // ink well around both swallowed it for screen readers).
    final row = LandGlow(
      landedKey: item.text,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            const SizedBox(width: 6),
            AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.effectsDuration,
              curve: AppMotion.effects,
              width: 6,
              height: 30,
              decoration: BoxDecoration(
                color: done ? c.accent : c.accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onOpen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppType.t12,
                              height: 1.3,
                              color: overdue && !done ? c.warning : c.muted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        if (widget.bell) ...[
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
                      style: taskTextStyle(context, done: done, strike: false),
                    ),
                  ],
                ),
              ),
            ),
            TaskCheck(
              done: done,
              onTap: done ? () {} : widget.onTick,
              semanticsLabel: done
                  ? '${item.text} done'
                  : 'Complete ${item.text}',
            ),
          ],
        ),
      ),
    );
    return SizeTransition(
      sizeFactor: _size.drive(const _Unit()),
      axisAlignment: -1,
      child: FadeTransition(
        opacity: _size.drive(const _Unit()),
        // Same tree done or not, so the tick animates in place.
        child: SwipeRow(
          start: done
              ? null
              : SwipeAction(
                  icon: Icons.check_rounded,
                  label: 'Done',
                  color: c.accent,
                  onCommit: widget.onSwipeDone,
                ),
          end: done
              ? null
              : SwipeAction(
                  icon: Icons.east_rounded,
                  label: 'Tomorrow',
                  color: c.warning,
                  onCommit: widget.onTomorrow,
                ),
          child: row,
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
