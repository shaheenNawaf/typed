import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_motion.dart';

/// A large whole number whose digits roll like an odometer's, smeared as
/// they speed up. Made for a value that a drag changes many times a second,
/// in steps of [step]; [RollingText] is for one that changes now and then.
///
/// It only ever rolls between amounts that exist: 9,500 goes to 10,000, not
/// past 9,800, and every digit turns the way the amount goes.
class RollingAmount extends StatefulWidget {
  final int value;

  /// How far apart the amounts are that it passes on the way.
  final int step;
  final String symbol;

  /// After the digits, not rolled: ".50".
  final String suffix;
  final double fontSize;
  final Color color;

  /// Of a 0, which is no amount yet.
  final Color zeroColor;
  final Color symbolColor;

  const RollingAmount({
    super.key,
    required this.value,
    required this.step,
    required this.symbol,
    this.suffix = '',
    required this.fontSize,
    required this.color,
    required this.zeroColor,
    required this.symbolColor,
  });

  @override
  State<RollingAmount> createState() => RollingAmountState();
}

@visibleForTesting
class RollingAmountState extends State<RollingAmount>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _moved = ValueNotifier(0);
  Duration _last = Duration.zero;
  _Glyphs? _glyphs;

  /// Where it is, in steps, and how fast it goes, in steps a second.
  double _at = 0;
  double _speed = 0;

  /// How far each place has opened, the ones first, and how fast.
  final _open = <double>[];
  final _openSpeed = <double>[];

  /// Typed amounts between two steps that it still has to pass.
  final _between = <int>{};

  double get _to => widget.value / widget.step;

  /// The amounts either side of where it is, and how far between them.
  (int, int, double) get roll {
    final n = _at.floor();
    final at = _at * widget.step;
    var low = n * widget.step;
    var high = low + widget.step;
    for (final v in _between) {
      if (v <= at + 1e-6) {
        low = math.max(low, v);
      } else {
        high = math.min(high, v);
      }
    }
    return (low, high, ((at - low) / (high - low)).clamp(0.0, 1.0));
  }

  static int _places(int v) => v.toString().length;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _snap();
  }

  void _snap() {
    _at = _to;
    _speed = 0;
    _between.clear();
    if (widget.value % widget.step != 0) _between.add(widget.value);
    final n = _places(widget.value);
    _open
      ..clear()
      ..addAll(List.filled(n, 1));
    _openSpeed
      ..clear()
      ..addAll(List.filled(n, 0));
    _moved.value++;
  }

  @override
  void didUpdateWidget(RollingAmount oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sameStep = oldWidget.step == widget.step;
    if (oldWidget.value == widget.value && sameStep) return;
    if (!sameStep || MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
      _snap();
      return;
    }
    if (widget.value % widget.step != 0) _between.add(widget.value);
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = math.min((elapsed - _last).inMicroseconds / 1e6, 0.034);
    _last = elapsed;
    final to = _to;
    const steps = 4;
    final h = dt / steps;
    final s = AppMotion.defaultSpatial;
    for (var i = 0; i < steps; i++) {
      _speed += (s.stiffness * (to - _at) - s.damping * _speed) * h;
      _at += _speed * h;
    }
    if (_at < 0) _at = _speed = 0;
    // A new place opens as its digit is halfway in.
    final (low, high, part) = roll;
    final count = _places(part < 0.5 ? low : high);
    while (_open.length < count) {
      _open.add(0);
      _openSpeed.add(0);
    }
    var still = (to - _at).abs() < 0.002 && _speed.abs() < 0.02;
    final o = AppMotion.standardFastSpatial;
    for (var i = 0; i < _open.length; i++) {
      final want = i < count ? 1.0 : 0.0;
      for (var n = 0; n < steps; n++) {
        _openSpeed[i] +=
            (o.stiffness * (want - _open[i]) - o.damping * _openSpeed[i]) * h;
        _open[i] += _openSpeed[i] * h;
      }
      still &= (want - _open[i]).abs() < 0.004;
    }
    if (still) {
      _ticker.stop();
      _snap();
    } else {
      _moved.value++;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _glyphs?.dispose();
    _glyphs = null;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _moved.dispose();
    _glyphs?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: MediaQuery.textScalerOf(
          context,
        ).clamp(maxScaleFactor: 1.3).scale(widget.fontSize),
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: widget.color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    if (!(_glyphs?.fits(style, widget) ?? false)) {
      _glyphs?.dispose();
      _glyphs = _Glyphs(style, widget);
    }
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, _glyphs!.height),
          painter: _AmountPainter(this, _glyphs!),
        ),
      ),
    );
  }
}

/// Every character the amount can need, laid out once.
class _Glyphs {
  final TextStyle style;
  final String symbolText;
  final String suffixText;
  final Color symbolColor;
  final Color zeroColor;
  final List<TextPainter> digits;

  /// One of the [_AmountPainter.copies] a moving digit is drawn as. They
  /// are added up, so all of them in one place are the digit itself.
  final List<TextPainter> faint;
  final TextPainter zero;
  final TextPainter comma;
  final TextPainter symbol;
  final TextPainter suffix;

  _Glyphs(this.style, RollingAmount w)
    : symbolText = w.symbol,
      suffixText = w.suffix,
      symbolColor = w.symbolColor,
      zeroColor = w.zeroColor,
      digits = [for (var d = 0; d < 10; d++) _lay('$d', style)],
      faint = [
        for (var d = 0; d < 10; d++)
          _lay(
            '$d',
            // [color] and [foreground] don't go together.
            TextStyle(
              inherit: false,
              fontFamily: style.fontFamily,
              fontFamilyFallback: style.fontFamilyFallback,
              fontSize: style.fontSize,
              fontWeight: style.fontWeight,
              height: style.height,
              letterSpacing: style.letterSpacing,
              fontFeatures: style.fontFeatures,
              fontVariations: style.fontVariations,
              textBaseline: style.textBaseline,
              leadingDistribution: style.leadingDistribution,
              foreground: Paint()
                ..blendMode = BlendMode.plus
                ..color = const Color.fromRGBO(
                  255,
                  255,
                  255,
                  1 / _AmountPainter.copies,
                ),
            ),
          ),
      ],
      zero = _lay('0', style.copyWith(color: w.zeroColor)),
      comma = _lay(',', style),
      symbol = _lay(
        w.symbol,
        style.copyWith(
          color: w.symbolColor,
          fontSize: style.fontSize! * 0.72,
          // DM Sans has no peso sign.
          fontFamily: 'Roboto',
          fontFamilyFallback: const ['Noto Sans', 'sans-serif'],
        ),
      ),
      suffix = _lay(w.suffix, style.copyWith(fontSize: style.fontSize! * 0.5));

  static TextPainter _lay(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  bool fits(TextStyle s, RollingAmount w) =>
      s == style &&
      w.symbol == symbolText &&
      w.suffix == suffixText &&
      w.zeroColor == zeroColor &&
      w.symbolColor == symbolColor;

  double get height => digits.first.height;
  late final double baseline = digits.first.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  late final double digitWidth = digits.map((d) => d.width).reduce(math.max);

  void dispose() {
    for (final p in [...digits, ...faint, zero, comma, symbol, suffix]) {
      p.dispose();
    }
  }
}

/// One place as it is drawn: the digit going out, the one coming in (-1 for
/// none), and whether it is moving fast enough to smear.
typedef _Column = ({int low, int high, double wide, double open, bool smeared});

class _AmountPainter extends CustomPainter {
  final RollingAmountState s;
  final _Glyphs g;

  _AmountPainter(this.s, this.g) : super(repaint: s._moved);

  /// A moving digit is this many faint ones in a row along its way, as a
  /// camera would see it. Far cheaper than a blur, and it needs no picture
  /// kept in memory.
  static const copies = 11;

  /// The digit of [v] at place [i], the ones being 0; -1 past its first.
  static int _digit(int v, int i) {
    for (var n = 0; n < i; n++) {
      v ~/= 10;
    }
    return v == 0 && i > 0 ? -1 : v % 10;
  }

  /// On the digits' baseline, whatever its own size.
  void _still(Canvas canvas, TextPainter p, double x) => p.paint(
    canvas,
    Offset(
      x,
      g.baseline - p.computeDistanceToActualBaseline(TextBaseline.alphabetic),
    ),
  );

  _Column _place(int i, int low, int high, double part) {
    final a = _digit(low, i);
    final b = _digit(high, i);
    final rolling = a != b && part > 0 && part < 1;
    // A place that turns with nearly every step is smeared throughout, or
    // it would flicker between sharp and not.
    final unit = math.pow(10, i);
    final step = s.widget.step;
    final lively = step % (unit * 10) != 0 && unit <= 2 * step;
    // As wide as the digit it shows, so a 1 leaves no hole; as the widest
    // while it spins, so the rest stand still.
    double width(int d) => g.digits[math.max(d, 0)].width;
    var wide = ui.lerpDouble(width(a < 0 ? b : a), width(b < 0 ? a : b), part)!;
    if (lively) {
      wide = ui.lerpDouble(
        wide,
        g.digitWidth,
        math.min(1, s._speed.abs() / 8),
      )!;
    }
    return (
      low: a,
      high: b,
      wide: wide,
      open: s._open[i].clamp(0.0, 1.0),
      smeared: rolling || lively,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (low, high, part) = s.roll;
    final rolling = s._ticker.isActive;
    final gap = g.height * 0.08;
    final columns = [
      for (var i = 0; i < s._open.length; i++)
        _place(i, low, rolling ? high : low, rolling ? part : 0),
    ];
    bool comma(int i) => i > 0 && i % 3 == 0;
    var width = g.symbol.width + gap + g.suffix.width;
    for (final (i, c) in columns.indexed) {
      width += (c.wide + (comma(i) ? g.comma.width : 0)) * c.open;
    }
    final fit = math.min(1.0, size.width / width);
    canvas.save();
    canvas.translate((size.width - width * fit) / 2, g.height * (1 - fit) / 2);
    canvas.scale(fit);
    _still(canvas, g.symbol, 0);
    var x = g.symbol.width + gap;
    final all = Rect.fromLTWH(x, 0, width - x, g.height);
    final value = s.widget.value;
    if (!rolling) {
      for (var i = columns.length - 1; i >= 0; i--) {
        final d = value == 0 ? g.zero : g.digits[columns[i].low];
        d.paint(canvas, Offset(x, 0));
        x += columns[i].wide;
        if (comma(i)) {
          _still(canvas, g.comma, x);
          x += g.comma.width;
        }
      }
    } else {
      // Drawn white and coloured as one, brightening as it leaves zero.
      final color = Color.lerp(
        s.widget.zeroColor,
        s.widget.color,
        s._at.clamp(0.0, 1.0),
      )!;
      final commas = <(double, double)>[];
      canvas.save();
      canvas.clipRect(all);
      canvas.saveLayer(
        all,
        Paint()..colorFilter = ColorFilter.mode(color, BlendMode.srcIn),
      );
      for (var i = columns.length - 1; i >= 0; i--) {
        final c = columns[i];
        final wide = c.wide * c.open;
        if (c.open > 0.02) {
          _column(canvas, c, x + wide / 2, part);
          if (comma(i)) commas.add((x + wide, c.open));
        }
        x += wide + (comma(i) ? g.comma.width * c.open : 0);
      }
      // Digits come and go through soft edges, clear of where they rest.
      canvas.drawRect(
        all,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, g.height),
            const [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            const [0, 0.17, 0.81, 1],
          ),
      );
      canvas
        ..restore()
        ..restore();
      for (final (at, open) in commas) {
        _seen(canvas, all, open, () => _still(canvas, g.comma, at));
      }
    }
    if (g.suffixText.isNotEmpty) _still(canvas, g.suffix, x);
    canvas.restore();
  }

  /// A place that is opening fades in, squeezed between its neighbours.
  static void _seen(Canvas canvas, Rect all, double open, VoidCallback draw) {
    if (open > 0.99) return draw();
    canvas.saveLayer(
      all,
      Paint()..color = Color.fromRGBO(0, 0, 0, open * open),
    );
    draw();
    canvas.restore();
  }

  void _column(Canvas canvas, _Column c, double middle, double part) {
    final smear = c.smeared
        ? math.min(g.height * 0.22, s._speed.abs() * g.height * 0.009)
        : 0.0;
    final all = Rect.fromLTRB(
      middle - g.digitWidth,
      0,
      middle + g.digitWidth,
      g.height,
    );
    _seen(canvas, all, c.open, () {
      if (c.low == c.high) {
        _smeared(canvas, c.low, middle, 0, smear);
      } else {
        _smeared(canvas, c.low, middle, -part * g.height, smear);
        _smeared(canvas, c.high, middle, (1 - part) * g.height, smear);
      }
    });
  }

  void _smeared(Canvas canvas, int d, double middle, double y, double smear) {
    if (d < 0 || y.abs() >= g.height + smear) return;
    final x = middle - g.digits[d].width / 2;
    if (smear < 0.4) {
      g.digits[d].paint(canvas, Offset(x, y));
      return;
    }
    for (var i = 0; i < copies; i++) {
      final at = y + smear * (i / (copies - 1) - 0.5);
      g.faint[d].paint(canvas, Offset(x, at));
    }
  }

  @override
  bool shouldRepaint(_AmountPainter old) => old.g != g || old.s != s;
}
