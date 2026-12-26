import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/intro_sound.dart';
import 'brand_mark.dart';
import 'intro_page.dart';
import 'the_dot.dart';
import 'voice_memo_sheet.dart' show CaptureExample, CaptureProgress;

/// The introduction's first page: the logo's full stop drops in, types the
/// example, and goes home. What it types is all there from the first touch,
/// and always with reduced motion.
class WelcomeIntro extends StatefulWidget {
  /// False when the page has been seen, on the way back to it.
  final bool play;

  /// Playing has begun, so the next visit is not the first.
  final VoidCallback onPlay;

  const WelcomeIntro({super.key, required this.play, required this.onPlay});

  @override
  State<WelcomeIntro> createState() => _WelcomeIntroState();
}

class _WelcomeIntroState extends State<WelcomeIntro> {
  static const _markSize = 104.0;

  /// The dot as a text cursor, and the air before it.
  static const _caretRadius = 4.2;
  static const _caretGap = 6.5;

  final _mark = GlobalKey();
  final _line = GlobalKey();
  final _taskIcon = GlobalKey();
  final _moneyIcon = GlobalKey();

  final _length = CaptureExample.line.length;
  late int _typed = _length;
  bool _task = true;
  bool _money = true;

  /// The drops in the air, money or not, each with its own fall.
  final _drops = <bool, List<DotBeat>>{};
  List<DotBeat>? _beats;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_beats != null) return;
    if (widget.play && !MediaQuery.disableAnimationsOf(context)) {
      _typed = 0;
      _task = _money = false;
      _beats = _script();
      widget.onPlay();
    } else {
      _beats = const [];
    }
  }

  static Duration _ms(int ms) => Duration(milliseconds: ms);

  List<DotBeat> _script() => [
    // The page arrives first.
    DotBeat.hold(_ms(300)),
    DotBeat.fall(_home, time: _ms(520)),
    DotBeat.hop(_home, time: _ms(330), arc: 44, hit: 10),
    DotBeat.hop(_home, time: _ms(200), arc: 13, hit: 5),
    DotBeat.hold(_ms(300)),
    // Sees the empty line and wonders, then goes.
    DotBeat.hold(_ms(520), mood: DotMood.curious, look: const Offset(-0.7, 1)),
    DotBeat.hop(_caret(0), time: _ms(460), arc: 46),
    DotBeat.hold(_ms(140)),
    for (var i = 1; i <= _length; i++) ...[
      DotBeat.follow(
        // One letter ahead: the spring trails by about that much, and the
        // dot must not sit on what it has just typed.
        _caret(i == _length || _ends(i) ? i : i + 1),
        time: _ms(CaptureExample.line[i - 1] == ' ' ? 62 : 42),
        kick: CaptureExample.line[i - 1] == ' ' ? 0 : 95,
        onStart: () {
          setState(() => _typed = i);
          // Every other letter, or it rattles.
          if (i.isOdd) IntroSound.play('tap', 0.16, 1.25 + i % 3 * 0.07);
        },
      ),
      if (_ends(i))
        DotBeat.follow(
          _caret(i),
          time: _ms(260),
          onStart: () => setState(() {
            final money = CaptureExample.phrases
                .firstWhere((p) => p.end == i)
                .money;
            _drops[money] = _fall(money);
          }),
        ),
    ],
    DotBeat.follow(_caret(_length), time: _ms(480)),
    DotBeat.hop(_home, time: _ms(620), arc: 60, hit: 12),
    DotBeat.hold(_ms(800), mood: DotMood.happy),
    DotBeat.hold(_ms(620), mood: DotMood.wink),
  ];

  /// Whether letter [i] is the last of an understood phrase.
  static bool _ends(int i) => CaptureExample.phrases.any((p) => p.end == i);

  List<DotBeat> _fall(bool money) => [
    DotBeat.hop(_icon(money), time: _ms(380), arc: 18, hit: 0),
    // Until the result has faded in under it.
    DotBeat.hold(
      AppMotion.fast,
      onStart: () {
        setState(() => money ? _money = true : _task = true);
        IntroSound.play('pop-1', 0.4, money ? 1.12 : 1);
      },
    ),
  ];

  void _showAll() => setState(() {
    _typed = _length;
    _task = _money = true;
    _drops.clear();
  });

  DotSpot? _home(RenderBox space) => dotSpotIn(
    space,
    _mark.currentContext?.findRenderObject(),
    BrandMark.stopAt * _markSize,
    BrandMark.stopRadius * _markSize,
  );

  /// Above the top of the screen, over its place in the logo.
  DotSpot? _above(RenderBox space) {
    final home = _home(space);
    if (home == null) return null;
    final top = space.globalToLocal(Offset.zero).dy;
    return DotSpot(Offset(home.at.dx, top - 20), home.r);
  }

  /// The example's text as it is laid out, with a painter to measure it.
  TextPainter? _measured;
  double? _measuredWidth;

  (RenderParagraph, TextPainter)? _text() {
    RenderObject? box = _line.currentContext?.findRenderObject();
    while (box != null && box is! RenderParagraph) {
      RenderObject? child;
      box.visitChildren((c) => child ??= c);
      box = child;
    }
    if (box is! RenderParagraph || !box.hasSize) return null;
    final width = box.constraints.maxWidth;
    if (_measured == null || _measuredWidth != width) {
      _measured?.dispose();
      _measuredWidth = width;
      _measured = TextPainter(
        text: box.text,
        textDirection: box.textDirection,
        textScaler: box.textScaler,
      )..layout(maxWidth: width);
    }
    return (box, _measured!);
  }

  /// On the baseline, just after letter [n].
  DotTarget _caret(int n) => (space) {
    final text = _text();
    if (text == null) return null;
    final (box, painter) = text;
    final caret = painter.getOffsetForCaret(TextPosition(offset: n), Rect.zero);
    var top = 0.0;
    var baseline = 0.0;
    for (final l in painter.computeLineMetrics()) {
      baseline = l.baseline;
      top += l.height;
      if (caret.dy < top - 1) break;
    }
    return dotSpotIn(
      space,
      box,
      Offset(
        caret.dx + (n == 0 ? _caretRadius : _caretGap),
        baseline - _caretRadius,
      ),
      _caretRadius,
    );
  };

  /// The understood phrase a drop falls out of.
  DotTarget _phrase(bool money) => (space) {
    final text = _text();
    if (text == null) return null;
    final (box, painter) = text;
    final p = CaptureExample.phrases.firstWhere((p) => p.money == money);
    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: p.start, extentOffset: p.end),
    );
    if (boxes.isEmpty) return null;
    return dotSpotIn(space, box, boxes.first.toRect().bottomCenter, 3);
  };

  DotTarget _icon(bool money) => (space) {
    final box = (money ? _moneyIcon : _taskIcon).currentContext
        ?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return dotSpotIn(
      space,
      box,
      box.size.center(Offset.zero),
      box.size.width / 2,
    );
  };

  @override
  void dispose() {
    _measured?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final page = IntroPage.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IntroFade(
          child: Column(
            children: [
              // The mark leaves its box's right quarter empty; this centres it.
              Padding(
                padding: const EdgeInsets.only(left: _markSize / 4),
                child: BrandMark(
                  key: _mark,
                  size: _markSize,
                  fg: c.fg,
                  accent: Colors.transparent,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Typed',
                style: TextStyle(
                  fontSize: AppType.t28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  color: c.fg,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Notes, tasks and money, in one quiet place.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.t15,
                  height: 1.5,
                  color: c.fg,
                ),
              ),
              const SizedBox(height: 20),
              CaptureExample(
                progress: CaptureProgress(
                  typed: _typed,
                  task: _task,
                  money: _money,
                  line: _line,
                  taskIcon: _taskIcon,
                  moneyIcon: _moneyIcon,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'No account. Everything stays on this device.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.t13_5,
                  height: 1.5,
                  color: c.muted,
                ),
              ),
            ],
          ),
        ),
        for (final MapEntry(key: money, value: beats) in _drops.entries)
          Positioned.fill(
            key: ValueKey(money),
            child: IntroFade(
              child: DotActor(
                start: _phrase(money),
                color: money ? c.income : c.accent,
                eyes: false,
                beats: beats,
                onDone: () => setState(() => _drops.remove(money)),
              ),
            ),
          ),
        Positioned.fill(
          key: const ValueKey('dot'),
          child: DotActor(
            start: _above,
            home: _home,
            beats: _beats!,
            color: c.accent,
            relay: page.dot,
            active: page.active,
            onSkip: _showAll,
          ),
        ),
      ],
    );
  }
}
