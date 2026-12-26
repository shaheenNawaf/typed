import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/cutoff.dart';
import '../utils/intro_sound.dart';
import 'ease_size.dart';
import 'intro_page.dart';
import 'the_dot.dart';

/// The introduction's payday page: the next weeks, and the dot walking from
/// today to the next payday, one hop a day. It stands between the rows,
/// never on a date. A picture only: the line above it says the same.
class PaydayWalk extends StatefulWidget {
  final PaydaySettings settings;
  final DateTime now;

  /// False when the page has been seen, on the way back to it.
  final bool play;

  /// Walking has begun, so the next visit is not the first.
  final VoidCallback onPlay;

  const PaydayWalk({
    super.key,
    required this.settings,
    required this.now,
    required this.play,
    required this.onPlay,
  });

  @override
  State<PaydayWalk> createState() => PaydayWalkState();
}

@visibleForTesting
class PaydayWalkState extends State<PaydayWalk> {
  static const _row = 56.0;
  static const _day = 32.0;

  /// Its size on the way, and once there. Both fit between two rows.
  static const _small = 8.0;
  static const _big = 11.0;

  /// Fewer weeks than this and the card would jump with each choice.
  static const _minWeeks = 4;

  final _grid = GlobalKey();
  List<DotBeat>? _beats;

  /// Days walked so far; all of them once it has [arrived].
  int walked = 0;
  bool arrived = false;

  DateTime get _today =>
      DateTime(widget.now.year, widget.now.month, widget.now.day);

  int get days => cutoffFor(widget.settings, widget.now).daysLeft(widget.now);

  /// Today's place in its week, from the first day of the week.
  late int _column;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    _column = (_today.weekday - first) % 7;
    if (_beats == null) {
      if (widget.play && !MediaQuery.disableAnimationsOf(context)) {
        _beats = _walk(first: true);
      } else {
        _beats = const [];
        _arrive();
      }
    }
    // A page only peeked at in a swipe has not been played.
    if (_beats!.isNotEmpty && IntroPage.of(context).active) widget.onPlay();
  }

  @override
  void didUpdateWidget(PaydayWalk oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.settings;
    if (old == widget.settings) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _beats = const [];
      _arrive();
    } else if (old.days.length == 1 && widget.settings.days.length == 1) {
      // Stepping the day of the month: straight there, not from today.
      _beats = _step();
    } else {
      _beats = _walk(first: false);
    }
  }

  void _arrive() {
    walked = days;
    arrived = true;
  }

  static Duration _ms(int ms) => Duration(milliseconds: ms);

  List<DotBeat> _walk({required bool first}) {
    walked = 0;
    arrived = false;
    final n = days;
    // A month away takes no longer than two weeks do.
    final pace = (1500 / n).round().clamp(48, 100);
    return [
      if (first) ...[
        // Over from the page before, as this one appears.
        DotBeat.hop(_over(0, _small), time: _ms(560), arc: 48, hit: 9),
        DotBeat.hold(_ms(240)),
      ] else ...[
        DotBeat.hop(_over(0, _small), time: _ms(320), arc: 40, hit: 6),
        DotBeat.hold(_ms(120)),
      ],
      for (var k = 1; k <= n; k++)
        DotBeat.hop(
          _over(k, k == n ? _big : _small),
          time: _ms(
            k == n
                ? 280
                : (_column + k) % 7 == 0
                ? 220
                : pace,
          ),
          // Low enough to stay off the dates in the row above.
          arc: k == n
              ? 9
              : (_column + k) % 7 == 0
              ? 20
              : 9,
          hit: k == n ? 14 : 3,
          mood: k == n ? DotMood.wide : DotMood.calm,
          // Already there when a touch cut the walk short.
          onStart: () => setState(() => arrived ? null : walked = k - 1),
        ),
      DotBeat.hold(
        _ms(900),
        mood: DotMood.happy,
        onStart: () {
          setState(_arrive);
          IntroSound.play('pop-1', 0.45);
        },
      ),
    ];
  }

  List<DotBeat> _step() {
    _arrive();
    return [DotBeat.hop(_over(days, _big), time: _ms(240), arc: 9, hit: 9)];
  }

  /// Standing on the day [k] days from today.
  DotTarget _over(int k, double r) => (space) {
    final box = _grid.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final i = _column + k;
    return dotSpotIn(
      space,
      box,
      Offset(
        (i % 7 + 0.5) * box.size.width / 7,
        (i ~/ 7 + 1) * _row - _day - r + 1,
      ),
      r,
    );
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final names = MaterialLocalizations.of(context);
    final page = IntroPage.of(context);
    final weeks = math.max(_minWeeks, (_column + days) ~/ 7 + 1);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IntroFade(
          child: ExcludeSemantics(
            // The rows are a fixed height; the line above grows in full.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                decoration: BoxDecoration(
                  color: c.listBg,
                  borderRadius: BorderRadius.circular(AppRadius.panel),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: Text(
                              names.narrowWeekdays[(names.firstDayOfWeekIndex +
                                      i) %
                                  7],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: AppType.t11,
                                fontWeight: FontWeight.w600,
                                color: c.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                    EaseSize(
                      duration: AppMotion.settle(AppMotion.standardFastSpatial),
                      curve: AppMotion.curve(AppMotion.standardFastSpatial),
                      alignment: Alignment.topCenter,
                      child: Column(
                        key: _grid,
                        children: [
                          for (var w = 0; w < weeks; w++)
                            SizedBox(
                              height: _row,
                              child: Row(
                                children: [
                                  for (var d = 0; d < 7; d++)
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: _dayCell(c, w * 7 + d - _column),
                                      ),
                                    ),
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
        Positioned.fill(
          child: DotActor(
            start: _over(0, _small),
            home: _over(days, _big),
            beats: _beats!,
            color: c.accent,
            relay: page.dot,
            active: page.active,
            onSkip: () => setState(_arrive),
          ),
        ),
      ],
    );
  }

  /// The day [k] days from today; before it, days gone by.
  Widget _dayCell(AppColors c, int k) {
    final payday = arrived && k == days;
    final passed = k > 0 && k <= walked && !payday;
    return AnimatedContainer(
      duration: AppMotion.duration(context, AppMotion.effectsDuration),
      curve: AppMotion.effects,
      width: _day,
      height: _day,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: payday
            ? c.fg
            : passed
            ? c.accent.withValues(alpha: 0.2)
            : c.accent.withValues(alpha: 0),
        border: k == 0 ? Border.all(color: c.muted, width: 1.5) : null,
      ),
      child: Text(
        '${DateTime(_today.year, _today.month, _today.day + k).day}',
        style: TextStyle(
          fontSize: AppType.t13_5,
          fontWeight: k < 0 ? FontWeight.w400 : FontWeight.w600,
          color: payday
              ? c.bg
              : k < 0
              ? c.muted.withValues(alpha: 0.6)
              : c.fg,
        ),
      ),
    );
  }
}
