import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/finance_utils.dart';
import '../utils/intro_sound.dart';
import 'intro_page.dart';
import 'payday_sheets.dart' show cutoffBudgetAmount;
import 'rolling_amount.dart';
import 'the_dot.dart';

/// The introduction's budget page: an amount to drag along a ruler, or to
/// tap and type. [controller] holds what will be saved, as typed; empty is
/// no budget, which is where it starts and what the ruler's zero means.
///
/// The dot hangs under the needle and sways with the drag. It is the same
/// at every amount: it has no opinion on anyone's money.
class BudgetDial extends StatefulWidget {
  final TextEditingController controller;
  final String currency;
  final int cutoffDays;
  final String? error;
  final ValueChanged<String> onChanged;

  /// False when the page has been seen, on the way back to it.
  final bool play;

  /// The dot is on its way in, so the next visit is not the first.
  final VoidCallback onPlay;

  const BudgetDial({
    super.key,
    required this.controller,
    required this.currency,
    required this.cutoffDays,
    required this.error,
    required this.onChanged,
    required this.play,
    required this.onPlay,
  });

  /// What one tick is worth, in whole units.
  static int stepFor(String currency) => switch (currency) {
    'PHP' || 'INR' => 500,
    'JPY' => 1000,
    'USD' || 'EUR' || 'GBP' => 25,
    _ => 50,
  };

  @override
  State<BudgetDial> createState() => _BudgetDialState();
}

class _BudgetDialState extends State<BudgetDial>
    with SingleTickerProviderStateMixin {
  static const _tick = 11.0;
  static const _needle = 46.0;
  static const _dot = 22.0;
  static const _height = _needle + 3 + 2 * _dot + 10;

  /// How far the ruler goes; a larger typed amount stretches it.
  static const _ticks = 200;

  late final int _step = BudgetDial.stepFor(widget.currency);
  final _focus = FocusNode();
  final _cue = DotCue();

  /// Where the ruler is, in ticks.
  late final AnimationController _pos;
  late int _max;
  late double _was;

  /// The tick last written by the ruler; null while the amount is a typed
  /// one that is not on it.
  int? _on;

  /// The ruler moves the amount, rather than following a typed one.
  bool _driving = false;
  bool _out = false;
  bool _writing = false;
  late String _seen;

  /// A flick fast enough to make the dot dizzy, in ticks a second.
  static const _fast = 60.0;
  bool _flung = false;

  /// Since the last tick that was felt.
  final _felt = Stopwatch()..start();
  List<DotBeat>? _beats;

  @override
  void initState() {
    super.initState();
    _seen = widget.controller.text;
    final at = _typed();
    _max = math.max(_ticks, at.ceil());
    _was = at;
    _pos = AnimationController.unbounded(vsync: this, value: at)
      ..addListener(_onMove);
    widget.controller.addListener(_onText);
    _focus.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _beats ??= widget.play && !MediaQuery.disableAnimationsOf(context)
        ? const [
            // Over from the page before, growing, as this one appears.
            DotBeat.hop(
              _home,
              time: Duration(milliseconds: 580),
              arc: 40,
              hit: 13,
            ),
            // Up at the ruler, the way it can go.
            DotBeat.hold(
              Duration(milliseconds: 1100),
              mood: DotMood.curious,
              look: Offset(0.7, -0.8),
            ),
          ]
        : const [];
    // A page only peeked at in a swipe has not been played.
    if (_beats!.isNotEmpty && IntroPage.of(context).active) widget.onPlay();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _pos.dispose();
    _focus.dispose();
    _cue.dispose();
    super.dispose();
  }

  // -- the amount -------------------------------------------------------------

  /// What is typed, in ticks; 0 when it is nothing or no amount.
  double _typed() {
    final minor = parseAmountToMinor(widget.controller.text, widget.currency);
    return minor == null ? 0 : minorToMajor(minor, widget.currency) / _step;
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.controller.text.length,
      );
    }
    setState(() {});
  }

  /// Typed (or set from outside): the ruler follows.
  void _onText() {
    if (widget.controller.text == _seen) return;
    _seen = widget.controller.text;
    setState(() {});
    if (_writing) return;
    // Up at what is being typed, with a nod for each key.
    _cue
      ..glance(const Offset(0, -1.1), 1.2)
      ..tap(3);
    final to = _typed();
    _max = math.max(_ticks, to.ceil());
    _driving = false;
    _on = null;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pos.value = to;
    } else {
      _pos.animateWith(
        SpringSimulation(AppMotion.standardFastSpatial, _pos.value, to, 0),
      );
    }
  }

  void _onMove() {
    final by = _pos.value - _was;
    _was = _pos.value;
    _cue.push(-by * _tick);
    if (!_driving) return;
    // The same past either end: it is the ruler that won't give.
    final out = _pos.value < -0.2 || _pos.value > _max + 0.2;
    if (out && !_out) IntroSound.play('tap', 0.3, 0.95);
    _out = out;
    _cue.mood = out ? DotMood.strain : DotMood.calm;
    final speed = _pos.velocity.abs();
    if (!out && speed > _fast) _flung = true;
    if (_flung) {
      // Wide-eyed all the way, and dizzy as it slows down.
      final slow = speed < 14;
      _cue.react(slow ? DotMood.dizzy : DotMood.wide, slow ? 1.5 : 0.25);
      _flung = !slow;
    }
    final n = _pos.value.round().clamp(0, _max);
    if (n == _on) return;
    _on = n;
    _writing = true;
    widget.controller.text = n == 0 ? '' : '${n * _step}';
    _writing = false;
    widget.onChanged(widget.controller.text);
    // Each tick is felt, until they come too fast to tell apart.
    if (_felt.elapsedMilliseconds >= 40) {
      _felt.reset();
      HapticFeedback.selectionClick();
      IntroSound.play('click', 0.14, 1.2);
      _cue.tap(0.7);
    }
  }

  // -- the ruler --------------------------------------------------------------

  void _grab() {
    if (_focus.hasFocus) {
      _focus.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
    }
    _pos.stop();
    _driving = true;
    _flung = false;
  }

  void _drag(double dx) {
    // Heavier past either end.
    final out = _pos.value < 0 || _pos.value > _max;
    _pos.value = (_pos.value - dx / _tick * (out ? 0.35 : 1)).clamp(
      -2.0,
      _max + 2.0,
    );
  }

  /// Lets go at [v] ticks a second: it glides on and stops on a tick.
  void _release(double v) {
    final from = _pos.value;
    final speed = v.clamp(-110.0, 110.0);
    final free = FrictionSimulation(0.135, from, speed).finalX;
    final to = free.round().clamp(0, _max).toDouble();
    void rest() => _pos.value = to;
    if (MediaQuery.disableAnimationsOf(context)) {
      rest();
      return;
    }
    final Simulation glide;
    if (free < 0 || free > _max) {
      glide = BouncingScrollSimulation(
        position: from,
        velocity: speed,
        leadingExtent: 0,
        trailingExtent: _max.toDouble(),
        spring: AppMotion.defaultSpatial,
      );
    } else if (speed.abs() > 4 && (to - from) * speed > 0) {
      glide = FrictionSimulation.through(from, to, speed, 3 * speed.sign);
    } else {
      glide = SpringSimulation(AppMotion.standardFastSpatial, from, to, speed);
    }
    _pos.animateWith(glide).then((_) {
      if (mounted) rest();
    });
  }

  /// One tick up or down, for a screen reader.
  void _nudge(int by) {
    _driving = true;
    _pos.value = (_pos.value.round() + by).clamp(0, _max).toDouble();
  }

  String _spoken(double ticks) {
    final major = ticks.clamp(0, _max) * _step;
    return major <= 0
        ? 'No budget'
        : '${currencySymbol(widget.currency)}'
              '${formatNumber(major.toDouble(), decimals: 0)}';
  }

  // -- the dot ----------------------------------------------------------------

  /// Hanging from the needle.
  static DotSpot? _home(RenderBox space) =>
      DotSpot(Offset(space.size.width / 2, _needle + 3 + _dot), _dot);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = widget.controller.text;
    final minor = parseAmountToMinor(text, widget.currency) ?? 0;
    final scale = math.pow(10, currencyDecimals(widget.currency)).toInt();
    final cents = minor % scale;
    final editing = _focus.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntroFade(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _focus.requestFocus,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Always there to be typed in and read out; seen while it is
                // being typed in.
                Opacity(
                  opacity: editing ? 1 : 0,
                  alwaysIncludeSemantics: true,
                  child: _field(c),
                ),
                if (!editing)
                  IgnorePointer(
                    child: RollingAmount(
                      value: minor ~/ scale,
                      suffix: cents == 0
                          ? ''
                          : '.${cents.toString().padLeft(2, '0')}',
                      symbol: currencySymbol(widget.currency),
                      step: _step,
                      fontSize: 56,
                      color: c.fg,
                      zeroColor: c.muted,
                      symbolColor: c.muted,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        IntroFade(child: _dayLine(c)),
        const SizedBox(height: 24),
        _ruler(c),
      ],
    );
  }

  Widget _field(AppColors c) {
    final style = TextStyle(
      fontSize: MediaQuery.textScalerOf(
        context,
      ).clamp(maxScaleFactor: 1.3).scale(56),
      height: 1.2,
      fontWeight: FontWeight.w700,
      color: c.fg,
    );
    return MediaQuery.withNoTextScaling(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            ExcludeSemantics(
              child: Text(
                currencySymbol(widget.currency),
                style: style.copyWith(
                  fontSize: style.fontSize! * 0.72,
                  color: c.muted,
                  fontFamily: 'Roboto',
                  fontFamilyFallback: const ['Noto Sans', 'sans-serif'],
                ),
              ),
            ),
            const SizedBox(width: 5),
            MergeSemantics(
              child: Semantics(
                label: 'Budget amount',
                child: IntrinsicWidth(
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: kAmountInputFormatters,
                    textInputAction: TextInputAction.done,
                    onChanged: widget.onChanged,
                    style: style,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: '0',
                      hintStyle: TextStyle(color: c.muted),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What it comes to a day; or how to set one; or what is wrong.
  Widget _dayLine(AppColors c) {
    final amount = cutoffBudgetAmount(widget.controller.text, widget.currency);
    final error = widget.error;
    return Text.rich(
      error != null
          ? TextSpan(
              text: error,
              style: TextStyle(color: c.destructive),
            )
          : amount == null
          ? const TextSpan(text: 'Drag the ruler, or tap the amount to type.')
          : TextSpan(
              children: [
                const TextSpan(text: 'About '),
                TextSpan(
                  text: formatWholeAmount(
                    (amount / widget.cutoffDays).floor(),
                    widget.currency,
                  ),
                  style: TextStyle(color: c.fg, fontWeight: FontWeight.w600),
                ),
                TextSpan(
                  text: ' a day over this ${widget.cutoffDays}-day cutoff.',
                ),
              ],
            ),
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: AppType.t13_5, height: 1.5, color: c.muted),
    );
  }

  Widget _ruler(AppColors c) {
    final at = _pos.value.roundToDouble();
    final page = IntroPage.of(context);
    return Semantics(
      container: true,
      slider: true,
      label: 'Budget ruler',
      value: _spoken(_typed()),
      increasedValue: _spoken(at + 1),
      decreasedValue: _spoken(at - 1),
      onIncrease: () => _nudge(1),
      onDecrease: () => _nudge(-1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onHorizontalDragStart: (_) => _grab(),
        onHorizontalDragUpdate: (d) => _drag(d.delta.dx),
        onHorizontalDragEnd: (d) => _release(-(d.primaryVelocity ?? 0) / _tick),
        onHorizontalDragCancel: () {
          if (_driving && !_pos.isAnimating) _release(0);
        },
        child: SizedBox(
          height: _height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: IntroFade(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _RulerPainter(
                        _pos,
                        max: _max,
                        tick: _tick,
                        needle: _needle,
                        ink: c.fg,
                        faint: c.muted,
                        accent: c.accent,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: DotActor(
                  start: _home,
                  beats: _beats!,
                  color: c.accent,
                  relay: page.dot,
                  active: page.active,
                  cue: _cue,
                  onSkip: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final Animation<double> pos;
  final int max;
  final double tick;
  final double needle;
  final Color ink;
  final Color faint;
  final Color accent;

  _RulerPainter(
    this.pos, {
    required this.max,
    required this.tick,
    required this.needle,
    required this.ink,
    required this.faint,
    required this.accent,
  }) : super(repaint: pos);

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    final reach = (middle / tick).ceil();
    final at = pos.value;
    final line = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = at.floor() - reach; i <= at.ceil() + reach; i++) {
      if (i < 0 || i > max) continue;
      final x = middle + (i - at) * tick;
      // Fades out towards both ends.
      final near = 1 - (x - middle).abs() / middle;
      if (near <= 0) continue;
      final big = i % 10 == 0;
      line.color = (big ? ink : faint).withValues(
        alpha: (big ? 0.9 : 0.5) * math.min(1, near * 2),
      );
      canvas.drawLine(
        Offset(x, 9),
        Offset(
          x,
          big
              ? 40
              : i.isEven
              ? 28
              : 22,
        ),
        line,
      );
    }
    canvas.drawLine(
      Offset(middle, 1.5),
      Offset(middle, needle - 1.5),
      Paint()
        ..color = accent
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.max != max ||
      old.ink != ink ||
      old.faint != faint ||
      old.accent != accent;
}
