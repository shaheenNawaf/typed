import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The introduction's sounds: short recordings of a tap, a click and two pops
/// (assets/sounds/CREDITS.md), never tones. Android only, and
/// silent whenever the phone is (SoundBox.kt).
abstract final class IntroSound {
  static const _channel = MethodChannel('com.z4yed.typed/sound');
  static const _names = ['tap', 'click', 'pop-1', 'pop-2'];

  /// Two of the same closer than this blur into a buzz.
  static const _gap = 55;

  /// How loud they are all together; each [play] says how they compare.
  static const _level = 1.8;

  static bool on = false;
  static final _clock = Stopwatch()..start();
  static final _last = <String, int>{};

  /// Hears every sound, in tests and in filmed demos.
  @visibleForTesting
  static void Function(String name, double volume, double rate)? listener;

  static bool get supported =>
      listener != null ||
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  static void open() => _call('open', _names);

  static void close() {
    on = false;
    _call('close');
  }

  /// [rate] is how fast it is played: 1 as recorded.
  static void play(String name, double volume, [double rate = 1]) {
    if (!on) return;
    final now = _clock.elapsedMilliseconds;
    if (now - (_last[name] ?? -_gap) < _gap) return;
    _last[name] = now;
    volume = math.min(volume * _level, 1);
    listener?.call(name, volume, rate);
    _call('play', {'name': name, 'volume': volume, 'rate': rate});
  }

  /// The dot coming down, [hit] hard.
  static void land(double hit) {
    if (hit <= 0) return;
    play('tap', 0.1 + 0.03 * hit, 0.95);
  }

  static Future<void> _call(String method, [Object? args]) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // Nothing here to play them.
    } on PlatformException {
      // It goes on in silence.
    }
  }
}
