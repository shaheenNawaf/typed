import 'package:flutter/material.dart';

import '../theme/app_motion.dart';
import 'the_dot.dart';

/// One page of the introduction. It doesn't slide: it stays where it is and
/// its words go or come ([IntroFade]), while the dot crosses over to the
/// next page ([dot]). Swiping it works as ever.
class IntroPage extends StatelessWidget {
  final PageController controller;
  final int index;

  /// The page it is on, or already on its way to.
  final bool active;
  final DotRelay dot;
  final Widget child;

  const IntroPage({
    super.key,
    required this.controller,
    required this.index,
    required this.active,
    required this.dot,
    required this.child,
  });

  static IntroPageScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IntroPageScope>()!;

  @override
  Widget build(BuildContext context) {
    final scope = IntroPageScope(
      controller: controller,
      index: index,
      active: active,
      dot: dot,
      child: child,
    );
    return ListenableBuilder(
      listenable: controller,
      // As far back as the page view has moved it.
      builder: (context, child) => FractionalTranslation(
        translation: Offset(scope.away, 0),
        child: child,
      ),
      child: scope,
    );
  }
}

class IntroPageScope extends InheritedWidget {
  final PageController controller;
  final int index;
  final bool active;
  final DotRelay dot;

  const IntroPageScope({
    super.key,
    required this.controller,
    required this.index,
    required this.active,
    required this.dot,
    required super.child,
  });

  /// How many pages the view is past this one; pulling past either end
  /// still moves it.
  double get away {
    if (!controller.hasClients) return 0;
    final p = controller.position;
    if (!p.hasContentDimensions || p.viewportDimension == 0) return 0;
    return p.pixels.clamp(p.minScrollExtent, p.maxScrollExtent) /
            p.viewportDimension -
        index;
  }

  @override
  bool updateShouldNotify(IntroPageScope old) => active != old.active;
}

/// What goes and comes with the page: all but the dot. The old words are
/// gone by halfway, and only then do the new ones appear.
class IntroFade extends StatelessWidget {
  final Widget child;

  const IntroFade({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final page = IntroPage.of(context);
    return ListenableBuilder(
      listenable: page.controller,
      builder: (context, child) => Opacity(
        opacity: (1 - page.away.abs() * 2).clamp(0.0, 1.0),
        child: child,
      ),
      child: child,
    );
  }
}

/// A line that sharpens out of a blur the first time its page is up, word
/// by word or all at once.
class IntroWords extends StatefulWidget {
  final String text;
  final TextStyle style;
  final bool play;
  final Duration delay;
  final bool byWord;

  const IntroWords(
    this.text, {
    super.key,
    required this.style,
    required this.play,
    this.delay = Duration.zero,
    this.byWord = true,
  });

  @override
  State<IntroWords> createState() => _IntroWordsState();
}

class _IntroWordsState extends State<IntroWords>
    with SingleTickerProviderStateMixin {
  static const _apart = 70;
  static const _each = 320;

  late final List<String> _words = widget.byWord
      ? widget.text.split(RegExp('(?<= )'))
      : [widget.text];
  late final int _start = widget.delay.inMilliseconds;
  late final int _total = _start + _apart * (_words.length - 1) + _each;
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total),
    value: widget.play ? 0 : 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_in.value == 1 || _in.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _in.value = 1;
    } else if (IntroPage.of(context).active) {
      _in.forward();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _in,
      builder: (context, _) => Text.rich(
        TextSpan(
          children: [
            for (final (i, word) in _words.indexed)
              TextSpan(text: word, style: _at(i)),
          ],
        ),
        style: widget.style,
      ),
    );
  }

  /// Null once it is there.
  TextStyle? _at(int i) {
    final t = (_in.value * _total - _start - i * _apart) / _each;
    if (t >= 1) return null;
    final seen = AppMotion.effects.transform(t.clamp(0.0, 1.0));
    final color = widget.style.color!;
    return TextStyle(
      foreground: Paint()
        ..color = color.withValues(alpha: color.a * seen)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 0.1 + 6 * (1 - seen)),
    );
  }
}
