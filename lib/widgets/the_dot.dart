import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_motion.dart';
import '../utils/intro_sound.dart';

// The dot: the full stop of `t.`, alive in the introduction
// (docs/VISUAL-IDENTITY.md, "The dot"). It never holds anything up: it
// ignores touches, and any touch sends it straight to its last place. At
// rest its eyes follow a finger, and it minds being poked.

/// Where the dot is asked to be, in its [DotActor]'s own coordinates.
class DotSpot {
  final Offset at;
  final double r;

  const DotSpot(this.at, this.r);
}

/// [at] in [box] as a spot in [space], wherever the two are in the tree; null
/// while [box] isn't laid out.
DotSpot? dotSpotIn(RenderBox space, RenderObject? box, Offset at, double r) {
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return DotSpot(space.globalToLocal(box.localToGlobal(at)), r);
}

/// Finds a spot, read every frame so it can move. Null when it can't be
/// measured right now; the last answer is kept.
typedef DotTarget = DotSpot? Function(RenderBox space);

/// What its eyes say. Only ever about the dot itself and how it is being
/// moved; never about the person's days or money.
enum DotMood {
  calm,

  /// Falling, flung along, or woken.
  wide,

  /// One eye larger, the head to one side.
  curious,

  /// Both shut in an arc.
  happy,
  wink,

  /// Screwed up, against something that won't give.
  strain,

  /// After too much of it.
  dizzy,

  /// Left alone for a while. Shut, not half shut: that looks bored.
  asleep,
}

enum _Move { hold, fall, hop, follow }

/// One thing the dot does.
class DotBeat {
  final _Move _move;
  final Duration time;
  final DotTarget? to;

  /// How high a hop rises above the straight line.
  final double arc;

  /// How hard it lands: the squash it goes into.
  final double hit;

  /// An upward nudge on the way in, for each letter it types.
  final double kick;
  final DotMood mood;

  /// Where it looks, from -1 to 1 each way, besides where it is going.
  final Offset look;
  final VoidCallback? onStart;

  /// Stays where it is.
  const DotBeat.hold(
    this.time, {
    this.mood = DotMood.calm,
    this.look = Offset.zero,
    this.onStart,
  }) : _move = _Move.hold,
       to = null,
       arc = 0,
       hit = 0,
       kick = 0;

  /// Drops, faster and faster, and lands.
  const DotBeat.fall(DotTarget this.to, {required this.time, this.hit = 15})
    : _move = _Move.fall,
      arc = 0,
      kick = 0,
      mood = DotMood.wide,
      look = Offset.zero,
      onStart = null;

  /// Jumps there on an arc and lands.
  const DotBeat.hop(
    DotTarget this.to, {
    required this.time,
    this.arc = 30,
    this.hit = 9,
    this.mood = DotMood.calm,
    this.onStart,
  }) : _move = _Move.hop,
       kick = 0,
       look = Offset.zero;

  /// Is pulled there on a spring, as a cursor is by the letters.
  const DotBeat.follow(
    DotTarget this.to, {
    required this.time,
    this.kick = 0,
    this.onStart,
  }) : _move = _Move.follow,
       arc = 0,
       hit = 0,
       mood = DotMood.calm,
       look = Offset.zero;
}

/// Pushes a resting dot about, and tells it how that feels.
class DotCue extends ChangeNotifier {
  double _push = 0;
  double _tap = 0;
  DotMood _mood = DotMood.calm;
  (DotMood, double)? _react;
  (Offset, double)? _glance;

  /// How it is until told otherwise.
  set mood(DotMood mood) {
    if (mood == _mood) return;
    _mood = mood;
    notifyListeners();
  }

  /// For [seconds], over its [mood].
  void react(DotMood mood, double seconds) {
    _react = (mood, seconds);
    notifyListeners();
  }

  /// Looks that way for [seconds].
  void glance(Offset look, double seconds) {
    _glance = (look, seconds);
    notifyListeners();
  }

  /// Dragged along by [dx] pixels.
  void push(double dx) {
    if (dx == 0) return;
    _push += dx;
    notifyListeners();
  }

  /// A small knock on the head.
  void tap(double hit) {
    _tap += hit;
    notifyListeners();
  }

  void _clear() {
    _push = _tap = 0;
    _react = null;
    _glance = null;
  }
}

/// One dot for a row of pages with a [DotActor] each: the page that comes up
/// takes it from wherever the last one had it.
class DotRelay {
  DotActorState? _holder;
}

/// Plays [beats] once over whatever it is laid on. With [onDone] it is
/// finished then; without, it stays on its last spot, blinks, looks about
/// and in the end falls asleep. Given other beats, it plays those from
/// wherever it is, so keep the list between builds.
class DotActor extends StatefulWidget {
  /// Where it comes from, when there is no dot to take over.
  final DotTarget start;

  /// Its own place, where it goes when there is nothing (left) to play.
  final DotTarget? home;
  final List<DotBeat> beats;
  final Color color;

  /// With one, there is a dot here only once this one is [active], and
  /// until another is.
  final DotRelay? relay;
  final bool active;

  /// A drop of colour has none.
  final bool eyes;
  final VoidCallback? onDone;

  /// What moves it once it rests.
  final DotCue? cue;

  /// A touch cut it short: it is on its way to its last place.
  final VoidCallback? onSkip;

  const DotActor({
    super.key,
    required this.start,
    this.home,
    required this.beats,
    required this.color,
    this.relay,
    this.active = true,
    this.eyes = true,
    this.cue,
    this.onDone,
    this.onSkip,
  });

  @override
  State<DotActor> createState() => DotActorState();
}

@visibleForTesting
class DotActorState extends State<DotActor>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  _DotBody _body = _DotBody();
  final _rnd = math.Random();
  Timer? _blink;
  Timer? _doze;
  static const _dozeAfter = Duration(seconds: 12);
  bool _asleep = false;

  /// What it feels and looks at for the moment, and for how much longer.
  DotMood _mood = DotMood.calm;
  double _moodLeft = 0;
  Offset _look = Offset.zero;
  double _lookLeft = 0;

  /// Knocked off its place, and on a spring until it is back.
  bool _loose = false;

  /// A finger down on the dot, and the pokes in a row so far.
  Offset? _down;
  int _pokes = 0;
  Duration _now = Duration.zero;
  Duration _beatStart = Duration.zero;
  DotSpot? _from;
  DotSpot? _to;
  int _i = -1;

  /// What it is playing, and whether the widget's own have had their turn.
  List<DotBeat> _beats = const [];
  bool _played = false;

  /// New beats follow on from the old: no going back to the start.
  bool _next = false;

  /// It was taken away in the middle of them.
  bool _cut = false;

  /// Where it stands between moves, even if that place moves.
  late DotTarget _ground = _home;

  DotTarget get _home => widget.home ?? widget.start;

  /// The dot is here, not on another page.
  bool get has => widget.relay == null || widget.relay!._holder == this;

  DotSpot get spot => _body.spot;
  double get lean => _body.lean.x;

  /// How it feels at rest.
  DotMood get mood {
    if (_moodLeft > 0) return _mood;
    final base = widget.cue?._mood ?? DotMood.calm;
    return base == DotMood.calm && _asleep ? DotMood.asleep : base;
  }

  bool get _resting => _i >= _beats.length;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    if (widget.onSkip != null) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    }
    widget.cue?.addListener(_onCue);
    if (widget.relay == null) {
      _play(widget.beats);
    } else if (widget.active) {
      _claim();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (has && _resting) _rest();
  }

  @override
  void didUpdateWidget(DotActor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final had = has;
    final same = identical(oldWidget.beats, widget.beats);
    if (!same) _played = false;
    if (widget.relay != null && widget.active && !oldWidget.active) _claim();
    if (!had || same) return;
    _stir();
    _play(widget.beats);
  }

  /// From wherever it is; from the start when it isn't anywhere yet.
  void _play(List<DotBeat> beats) {
    _beats = beats;
    _played = true;
    if (beats.isEmpty) {
      _i = 0;
      _ground = _home;
      return;
    }
    _next = _body.r > 0;
    if (!_next) _ground = widget.start;
    _i = -1;
    if (!_ticker.isActive) {
      _now = Duration.zero;
      _ticker.start();
    }
  }

  void _claim() {
    if (widget.relay!._holder == null) {
      widget.relay!._holder = this;
      _play(widget.beats);
      return;
    }
    // Where the other one has it, seen from here, takes a layout to know.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) _take();
    });
  }

  void _take() {
    final from = widget.relay!._holder;
    if (from == this) return;
    widget.relay!._holder = this;
    final there = from?.context.findRenderObject();
    final here = context.findRenderObject();
    if (from != null && there is RenderBox && here is RenderBox) {
      _body.dispose();
      _body = from._give();
      _body.at = here.globalToLocal(there.localToGlobal(_body.at));
    }
    if (_cut) {
      _cut = false;
      widget.onSkip?.call();
    }
    // What it already played here isn't played again: it only comes back.
    final moves = !MediaQuery.disableAnimationsOf(context);
    setState(() {
      if (widget.beats.isNotEmpty && !_played) {
        _play(widget.beats);
      } else if (moves && _body.r > 0) {
        _play([DotBeat.hop(_home, time: _back, arc: 34, hit: 8)]);
      } else {
        _play(const []);
        _rest();
      }
    });
  }

  static const _back = Duration(milliseconds: 480);

  /// Hands over its body, and has none from then on.
  _DotBody _give() {
    final body = _body;
    _ticker.stop();
    _blink?.cancel();
    _doze?.cancel();
    _cut = !_resting;
    _i = _beats.length;
    _asleep = _loose = false;
    _moodLeft = _lookLeft = 0;
    setState(() => _body = _DotBody());
    return body;
  }

  @override
  void dispose() {
    if (widget.relay?._holder == this) widget.relay!._holder = null;
    if (widget.onSkip != null) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    }
    widget.cue?.removeListener(_onCue);
    _blink?.cancel();
    _doze?.cancel();
    _ticker.dispose();
    _body.dispose();
    super.dispose();
  }

  /// Nothing is asked of it: it blinks, and in time falls asleep.
  void _rest() {
    if (!widget.eyes || MediaQuery.disableAnimationsOf(context)) return;
    if (_asleep) return;
    _planBlink();
    if (_doze?.isActive ?? false) return;
    _doze = Timer(_dozeAfter, () {
      if (!mounted) return;
      _asleep = true;
      _wake();
    });
  }

  /// Something happens, and it is wide awake.
  void _stir() {
    _blink?.cancel();
    _doze?.cancel();
    if (_asleep) _feel(DotMood.wide, 0.4);
    _asleep = false;
  }

  void _feel(DotMood mood, double seconds) {
    _mood = mood;
    _moodLeft = seconds;
  }

  void _onCue() {
    final cue = widget.cue!;
    if (!has || MediaQuery.disableAnimationsOf(context)) return cue._clear();
    if (!_resting) {
      final last = _beats.lastIndexWhere((b) => b._move == _Move.hop);
      // On its way it can't be pushed; once there, looking about can wait.
      if (_i <= last) return cue._clear();
      _i = _beats.length;
    }
    _stir();
    if (cue._push != 0 || cue._tap != 0) _loose = true;
    if (cue._react case (final mood, final seconds)) _feel(mood, seconds);
    if (cue._glance case (final look, final seconds)) {
      _look = look;
      _lookLeft = seconds;
    }
    cue
      .._react = null
      .._glance = null;
    _wake();
  }

  /// Ticks again, from rest.
  void _wake() {
    if (_ticker.isActive) return;
    _blink?.cancel();
    _now = Duration.zero;
    _ticker.start();
  }

  void _onPointer(PointerEvent e) {
    if (!has) return;
    if (!_resting) {
      if (e is! PointerDownEvent) return;
      final last = _beats.lastIndexWhere((b) => b._move == _Move.hop);
      if (_i >= last) return;
      if (_i < 0 && !_next && !_stand()) return;
      widget.onSkip?.call();
      _begin(last, _now);
      return;
    }
    if (!widget.eyes || MediaQuery.disableAnimationsOf(context)) return;
    if (e is! PointerDownEvent &&
        e is! PointerMoveEvent &&
        e is! PointerUpEvent) {
      return;
    }
    final space = context.findRenderObject();
    if (space is! RenderBox || !space.hasSize) return;
    // It watches the finger, further out the further off it is.
    final way = space.globalToLocal(e.position) - _body.at;
    _look = way / (way.distance + 40);
    _lookLeft = 0.9;
    _stir();
    if (e is PointerDownEvent) {
      final reach = math.max(_body.r, 20) + 4;
      _down = way.distance < reach ? e.position : null;
    } else if (e is PointerUpEvent) {
      final down = _down;
      _down = null;
      if (down != null && (e.position - down).distance < kTouchSlop) _poke();
    }
    _wake();
  }

  /// It jumps, and likes it; four in a row are too many.
  void _poke() {
    if (_mood == DotMood.dizzy && _moodLeft > 0) return;
    _pokes = _moodLeft > 0 ? _pokes + 1 : 1;
    _loose = true;
    _body.velocity += Offset(0, -_body.r * 26);
    _body.squash.v += 7;
    _lookLeft = 0;
    final dizzy = _pokes >= 4;
    _feel(dizzy ? DotMood.dizzy : DotMood.happy, dizzy ? 1.6 : 1.1);
    if (dizzy) _pokes = 0;
    IntroSound.play('pop-2', 0.5, 1 + _pokes * 0.08);
  }

  DotSpot? _measure(DotTarget target) {
    final space = context.findRenderObject();
    return space is RenderBox && space.hasSize ? target(space) : null;
  }

  /// Puts it on its ground; false while that can't be measured.
  bool _stand() {
    final spot = _measure(_ground);
    if (spot != null) _body.stand(spot);
    return spot != null;
  }

  void _begin(int i, Duration at) {
    _i = i;
    _beatStart = at;
    _from = _to = _body.spot;
    final beat = _beats[i];
    _body.velocity += Offset(0, -beat.kick);
    beat.onStart?.call();
  }

  /// A gap this long is the app having been left: it goes on from where it
  /// was, instead of being all done on the way back.
  static const _away = Duration(milliseconds: 250);

  void _tick(Duration elapsed) {
    final gap = elapsed - _now;
    if (gap > _away) _beatStart += gap - const Duration(milliseconds: 16);
    final dt = gap.inMicroseconds / 1e6;
    _now = elapsed;
    if (_resting) {
      final cue = widget.cue;
      final spot = _loose ? _measure(_ground) : null;
      if (spot == null) {
        _stand();
      } else {
        _body.sway(spot, cue?._push ?? 0, cue?._tap ?? 0, dt);
        cue
          ?.._push = 0
          .._tap = 0;
      }
      _moodLeft = math.max(0, _moodLeft - dt);
      _lookLeft = math.max(0, _lookLeft - dt);
      _body.settle(
        dt,
        mood: mood,
        look: _lookLeft > 0 ? _look : Offset.zero,
        // It hangs from where it belongs, so pulled left it turns right.
        lean: spot == null ? 0 : (spot.at.dx - _body.at.dx) / _body.r,
      );
      if (_body.isStill &&
          _moodLeft == 0 &&
          _lookLeft == 0 &&
          (spot == null || _body.isAt(spot))) {
        _loose = false;
        _stand();
        _ticker.stop();
        _rest();
      }
      return;
    }
    if (_i < 0) {
      if (!_next && !_stand()) return;
      _begin(0, elapsed);
    }
    while (elapsed - _beatStart >= _beats[_i].time) {
      final beat = _beats[_i];
      if (beat.to != null) {
        _ground = beat.to!;
        if (beat._move != _Move.follow) {
          _to = _measure(beat.to!) ?? _to;
          _body.land(_to!, beat.hit);
          IntroSound.land(beat.hit);
        }
      }
      if (_i == _beats.length - 1) {
        _i++;
        if (widget.onDone != null) {
          _ticker.stop();
          widget.onDone!();
        }
        return;
      }
      _begin(_i + 1, _beatStart + beat.time);
    }
    final beat = _beats[_i];
    switch (beat._move) {
      case _Move.hold:
        _stand();
      case _Move.follow:
        _to = _measure(beat.to!) ?? _to;
        _body.pull(_to!, dt);
      case _Move.fall || _Move.hop:
        final from = _from!;
        final to = _to = _measure(beat.to!) ?? _to!;
        final q =
            (elapsed - _beatStart).inMicroseconds / beat.time.inMicroseconds;
        final fall = beat._move == _Move.fall;
        // Sideways eases in and out a little; the arc is thrown, not eased.
        final side = fall ? q : q + (q * q * (3 - 2 * q) - q) * 0.4;
        final down = fall ? q * q : q;
        _body.moveTo(
          DotSpot(
            Offset(
              from.at.dx + (to.at.dx - from.at.dx) * side,
              from.at.dy +
                  (to.at.dy - from.at.dy) * down -
                  beat.arc * 4 * q * (1 - q),
            ),
            from.r + (to.r - from.r) * q,
          ),
          dt,
        );
    }
    _body.settle(dt, mood: beat.mood, look: beat.look);
  }

  void _planBlink() {
    _blink?.cancel();
    _blink = Timer(Duration(milliseconds: 2200 + _rnd.nextInt(2800)), () {
      if (!mounted || _ticker.isActive) return;
      switch (_rnd.nextInt(5)) {
        case 0 || 1:
          _body.blink();
        case 2:
          _body.blink(twice: true);
        default:
          _look = Offset(_rnd.nextBool() ? 0.9 : -0.9, _rnd.nextDouble() - 0.6);
          _lookLeft = 0.7;
      }
      _wake();
    });
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _DotPainter(
              _body,
              widget.color,
              eyes: widget.eyes,
              // At rest nothing ticks, so a new layout is met here.
              onPaint: () {
                if (has && _resting && !_ticker.isActive) _stand();
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// One value on a spring, stepped by hand because its target keeps moving.
class _Sprung {
  final SpringDescription spring;
  double x;
  double v = 0;
  double _to;

  _Sprung(this.spring, this.x) : _to = x;

  void step(double to, double dt) {
    _to = to;
    v += (spring.stiffness * (to - x) - spring.damping * v) * dt;
    x += v * dt;
  }

  bool get isStill => (x - _to).abs() < 0.002 && v.abs() < 0.02;
}

/// What a shut eye bends into.
enum _Line { arc, chevron, spiral, dip }

/// One eye: open at 0, a flat line at half, bent into its [line] at 1. It
/// shuts first and then bends; both at once would read as four eyes.
class _Eye {
  final shut = _Sprung(AppMotion.defaultSpatial, 0);
  _Line line = _Line.arc;

  void step(_Line? to, double dt) {
    // From one line to another by way of the flat one.
    final turning = to != null && to != line && shut.x > 0.5;
    if (to != null && !turning) line = to;
    shut.step(to == null || turning ? 0 : 1, dt);
  }

  double get open => (1 - shut.x * 2).clamp(0.0, 1.0);
  double get bend => (shut.x * 2 - 1).clamp(0.0, 1.0);
}

/// How a mood looks: an open eye's height and width, how much larger the
/// right one is, how far the head is tilted, and the lines the eyes shut
/// into.
typedef _Face = ({
  double tall,
  double wide,
  double odd,
  double tilt,
  _Line? left,
  _Line? right,
});

class _DotBody extends ChangeNotifier {
  Offset at = Offset.zero;

  /// Nothing to see until it has been put somewhere.
  double r = 0;
  Offset velocity = Offset.zero;

  /// Below zero is flat and wide, above is tall.
  final squash = _Sprung(AppMotion.jelly, 0);
  final lookX = _Sprung(AppMotion.defaultSpatial, 0);
  final lookY = _Sprung(AppMotion.defaultSpatial, 0);
  final tall = _Sprung(AppMotion.fastSpatial, 1);
  final wide = _Sprung(AppMotion.fastSpatial, 1);
  final odd = _Sprung(AppMotion.fastSpatial, 0);
  final tilt = _Sprung(AppMotion.fastSpatial, 0);

  /// The whole of it, turned by a drag.
  final lean = _Sprung(AppMotion.fastSpatial, 0);
  final left = _Eye();
  final right = _Eye();

  /// Seconds into feeling dizzy, for the turning.
  double spin = 0;

  static const _calm = (
    tall: 1.0,
    wide: 1.0,
    odd: 0.0,
    tilt: 0.0,
    left: null,
    right: null,
  );

  static _Face _face(DotMood mood) => switch (mood) {
    DotMood.calm => _calm,
    DotMood.wide => (
      tall: 1.16,
      wide: 1.45,
      odd: 0,
      tilt: 0,
      left: null,
      right: null,
    ),
    DotMood.curious => (
      tall: 1.04,
      wide: 1.15,
      odd: 0.2,
      tilt: -0.16,
      left: null,
      right: null,
    ),
    DotMood.happy => (
      tall: 1,
      wide: 1,
      odd: 0,
      tilt: 0,
      left: _Line.arc,
      right: _Line.arc,
    ),
    DotMood.wink => (
      tall: 1.05,
      wide: 1.15,
      odd: 0,
      tilt: 0.16,
      left: null,
      right: _Line.arc,
    ),
    DotMood.strain => (
      tall: 1,
      wide: 1,
      odd: 0,
      tilt: 0,
      left: _Line.chevron,
      right: _Line.chevron,
    ),
    DotMood.dizzy => (
      tall: 1,
      wide: 1,
      odd: 0,
      tilt: 0,
      left: _Line.spiral,
      right: _Line.spiral,
    ),
    DotMood.asleep => (
      tall: 1,
      wide: 1,
      odd: 0,
      tilt: 0,
      left: _Line.dip,
      right: _Line.dip,
    ),
  };

  /// Seconds left of a blink.
  double _blinking = 0;
  static const _blinkTime = 0.16;

  /// 1 is open, 0 shut.
  double get lids =>
      _blinking <= 0 ? 1 : (1 - 2 * _blinking / _blinkTime).abs();

  void blink({bool twice = false}) {
    _blinking = _blinkTime;
    _again = twice;
  }

  bool _again = false;

  DotSpot get spot => DotSpot(at, r);

  bool get isStill =>
      _blinking <= 0 &&
      squash.isStill &&
      lookX.isStill &&
      lookY.isStill &&
      tall.isStill &&
      wide.isStill &&
      odd.isStill &&
      tilt.isStill &&
      lean.isStill &&
      left.shut.isStill &&
      right.shut.isStill;

  void moveTo(DotSpot spot, double dt) {
    if (dt > 0) velocity = (spot.at - at) / dt;
    at = spot.at;
    r = spot.r;
  }

  void land(DotSpot spot, double hit) {
    stand(spot);
    squash.v -= hit;
    // A hard one makes it shut its eyes.
    if (hit > 11) blink();
  }

  void stand(DotSpot spot) {
    at = spot.at;
    r = spot.r;
    velocity = Offset.zero;
  }

  /// Knocked aside by [push] pixels of drag and hit on the head, and on
  /// its way back to [spot]. Never further than its own width.
  void sway(DotSpot spot, double push, double hit, double dt) {
    velocity += Offset(push * 11, 0);
    squash.v -= hit;
    pull(spot, dt, AppMotion.defaultSpatial);
    final far = at.dx - spot.at.dx;
    if (far.abs() > spot.r) {
      at = Offset(spot.at.dx + spot.r * far.sign, at.dy);
      velocity = Offset(0, velocity.dy);
    }
  }

  bool isAt(DotSpot spot) =>
      (at - spot.at).distance < 0.05 && velocity.distance < 1;

  void pull(DotSpot spot, double dt, [SpringDescription? spring]) {
    final s = spring ?? AppMotion.fastSpatial;
    _steps(dt, (h) {
      velocity += ((spot.at - at) * s.stiffness - velocity * s.damping) * h;
      at += velocity * h;
    });
    r = spot.r;
  }

  /// Lets the springs catch up.
  void settle(
    double dt, {
    DotMood mood = DotMood.calm,
    Offset look = Offset.zero,
    double lean = 0,
  }) {
    _blinking = math.max(0, _blinking - dt);
    if (_blinking == 0 && _again) blink();
    final face = _face(mood);
    spin = mood == DotMood.dizzy ? spin + dt : 0;
    if (spin > 0) look = Offset.fromDirection(spin * 9, 0.45);
    _steps(dt, (h) {
      squash.step(0, h);
      // It looks where it is going.
      lookX.step((look.dx + velocity.dx * 0.0009).clamp(-1.1, 1.1), h);
      lookY.step((look.dy + velocity.dy * 0.0006).clamp(-1.0, 1.0), h);
      tall.step(face.tall, h);
      wide.step(face.wide, h);
      odd.step(face.odd, h);
      tilt.step(face.tilt, h);
      this.lean.step(lean.clamp(-0.36, 0.36), h);
      left.step(face.left, h);
      right.step(face.right, h);
    });
    notifyListeners();
  }

  /// Small even steps; a long frame counts as two at most, so a stutter
  /// never throws a spring.
  static void _steps(double dt, void Function(double h) step) {
    const n = 4;
    final h = math.min(dt, 0.034) / n;
    for (var i = 0; i < n; i++) {
      step(h);
    }
  }
}

class _DotPainter extends CustomPainter {
  final _DotBody body;
  final Color color;
  final bool eyes;
  final VoidCallback onPaint;

  _DotPainter(
    this.body,
    this.color, {
    required this.eyes,
    required this.onPaint,
  }) : super(repaint: body);

  /// Off-white on the usual accents; ink on the pale ones (Nord and
  /// Monochrome dark), where white would vanish.
  static Color eyesOn(Color accent) => accent.computeLuminance() > 0.4
      ? const Color(0xFF16181B)
      : const Color(0xFFFDFDFF);

  static double _between(double a, double b, double x) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    onPaint();
    final r = body.r;
    if (r <= 0) return;
    final q = body.squash.x.clamp(-0.42, 0.42);
    final sx = 1 - q * 0.75;
    final sy = 1 + q;
    // It squashes onto the ground it stands on, not around its middle.
    final cy = body.at.dy + r * (1 - sy);
    final stretch = (body.velocity.distance / 4200).clamp(0.0, 0.3);

    canvas.save();
    canvas.translate(body.at.dx, cy);
    canvas.scale(sx, sy);
    canvas.rotate(body.velocity.direction);
    canvas.scale(1 + stretch, 1 - stretch * 0.7);
    canvas.drawCircle(Offset.zero, r, Paint()..color = color);
    canvas.restore();

    // At reading size it is a plain full stop; the eyes need room.
    final seen = eyes ? _between(6.2, 9, r) : 0.0;
    if (seen == 0) return;
    final ink = Paint()..color = eyesOn(color).withValues(alpha: seen);
    final line = Paint()
      ..color = ink.color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = r * 0.13;
    canvas.save();
    canvas.translate(body.at.dx, cy);
    canvas.rotate(body.lean.x);
    canvas.translate(
      body.lookX.x * r * 0.26,
      body.lookY.x * r * 0.2 - r * 0.2 * sy,
    );
    canvas.rotate(body.tilt.x);
    for (final (eye, side) in [(body.left, -1), (body.right, 1)]) {
      final bend = eye.bend;
      canvas.save();
      canvas.translate(side * r * 0.33 * sx * (1 + 0.12 * bend), 0);
      if (bend == 0) {
        _open(canvas, eye.open * body.lids, r, sy, 1 + body.odd.x * side, ink);
      } else {
        _shut(canvas, eye.line, bend, r * 0.17, side, line);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  void _open(
    Canvas canvas,
    double open,
    double r,
    double sy,
    double k,
    Paint ink,
  ) {
    // As wide, once closed, as the line that takes over.
    final w = r * ui.lerpDouble(0.47, 0.27 * body.wide.x * k, open)!;
    final h = math.max(r * 0.13, r * 0.64 * body.tall.x * k * sy * open);
    final eye = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(eye, Radius.circular(math.min(w, h) / 2)),
      ink,
    );
  }

  void _shut(
    Canvas canvas,
    _Line kind,
    double bend,
    double m,
    int side,
    Paint line,
  ) {
    final path = Path();
    switch (kind) {
      case _Line.arc:
        path
          ..moveTo(-m, m * 0.5 * bend)
          ..quadraticBezierTo(0, -m * 1.3 * bend, m, m * 0.5 * bend);
      case _Line.dip:
        path
          ..moveTo(-m, -m * 0.2 * bend)
          ..quadraticBezierTo(0, m * 1.1 * bend, m, -m * 0.2 * bend);
      case _Line.chevron:
        // Both point in: > <
        path
          ..moveTo(side * m, -m * 0.95 * bend)
          ..lineTo(-side * m * 0.75, 0)
          ..lineTo(side * m, m * 0.95 * bend);
      case _Line.spiral:
        const turns = 1.6;
        const steps = 28;
        for (var i = 0; i <= steps; i++) {
          final q = i / steps;
          final p = Offset.fromDirection(
            q * turns * 2 * math.pi - side * body.spin * 7,
            m * 1.75 * q,
          );
          i == 0
              ? path.moveTo(p.dx, p.dy * bend)
              : path.lineTo(p.dx, p.dy * bend);
        }
        line = Paint()
          ..color = line.color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = line.strokeWidth * 0.68;
    }
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(_DotPainter old) =>
      old.body != body || old.color != color || old.eyes != eyes;
}
