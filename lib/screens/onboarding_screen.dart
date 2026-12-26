import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/cutoff.dart';
import '../utils/intro_sound.dart';
import '../widgets/brand_mark.dart';
import '../widgets/budget_dial.dart';
import '../widgets/ease_size.dart';
import '../widgets/intro_page.dart';
import '../widgets/payday_sheets.dart';
import '../widgets/payday_walk.dart';
import '../widgets/the_dot.dart';
import '../widgets/welcome_intro.dart';

/// What the introduction changed; null means leave it alone. [budget] is in
/// minor units, and 0 means the user cleared an existing budget.
typedef OnOnboardingFinish =
    void Function({PaydaySettings? payday, int? budget});

/// First-launch introduction: one line becoming a task and an expense, then
/// payday and an optional budget until it. Shown once (and again from
/// Settings > "Replay introduction", with the current settings).
class OnboardingScreen extends StatefulWidget {
  final OnOnboardingFinish onFinish;
  final PaydaySettings initialPayday;
  final CutoffBudget? initialBudget;

  /// The currency of a new budget, when there is none to take it from.
  final String currency;
  final DateTime? now;

  /// Finished, and laid over the app itself: it fades, its dot flies to the
  /// full stop of the [BrandMark] at [landing], and it calls [onLeft]. The
  /// app under it is in use from the start.
  final bool leaving;
  final BuildContext? Function()? landing;
  final VoidCallback? onLeft;

  const OnboardingScreen({
    super.key,
    required this.onFinish,
    this.leaving = false,
    this.landing,
    this.onLeft,
    this.initialPayday = PaydaySettings.standard,
    this.initialBudget,
    this.currency = 'PHP',
    this.now,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final PageController _controller = PageController();
  final _keys = FocusNode();
  final _dot = DotRelay();

  /// The page it is on, or already on its way to.
  int _page = 0;

  /// Its way out, and whether the dot has somewhere to go.
  late final AnimationController _out = AnimationController(vsync: this);
  bool _flies = false;

  late final PaydaySettings _startPayday;
  late PaydaySettings _payday;
  late final String _startBudget;
  late final TextEditingController _budget;
  late final String _currency;
  late final DateTime _now;
  bool _finished = false;

  /// Each page plays once; coming back to one shows it whole.
  bool _welcomed = false;
  bool _walked = false;
  bool _dialled = false;
  String? _budgetError;
  bool _sound = true;

  static const _pageCount = 3;

  bool get _isLast => _page == _pageCount - 1;

  @override
  void initState() {
    super.initState();
    _startPayday = widget.initialPayday;
    _payday = _startPayday;
    _startBudget = cutoffBudgetText(widget.initialBudget);
    _budget = TextEditingController(text: _startBudget);
    _currency = widget.initialBudget?.currency ?? widget.currency;
    _now = widget.now ?? DateTime.now();
    IntroSound.open();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setSound(_sound);
  }

  @override
  void didUpdateWidget(OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving && !oldWidget.leaving) {
      _setSound(false);
      // The app's first frame is a long one; nothing moves until it is there.
      WidgetsBinding.instance.addPostFrameCallback((_) => _leave());
    }
  }

  static const _fade = Duration(milliseconds: 340);
  static const _flight = Duration(milliseconds: 600);

  void _leave() {
    if (!mounted) return;
    setState(() => _flies = widget.landing?.call()?.mounted ?? false);
    _out
      ..duration = _flies ? _flight + const Duration(milliseconds: 60) : _fade
      ..forward().whenComplete(() {
        if (mounted) widget.onLeft?.call();
      });
  }

  /// [from] to [to] milliseconds into leaving, from 1 to 0.
  double _gone(int from, int to) {
    final at = _out.value * (_out.duration?.inMilliseconds ?? 0);
    return 1 - ((at - from) / (to - from)).clamp(0.0, 1.0);
  }

  /// Not where nothing moves, nor over a screen reader's voice.
  bool get _makesSound =>
      IntroSound.supported &&
      !MediaQuery.disableAnimationsOf(context) &&
      !MediaQuery.accessibleNavigationOf(context);

  void _setSound(bool sound) {
    _sound = sound;
    IntroSound.on = sound && _makesSound;
  }

  /// Leaves the page it is on as it was: a ruler that was only played with
  /// is not a budget. What was set on the pages before still counts.
  void _skip() {
    if (_isLast) _budget.text = _startBudget;
    _finish();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    final text = _budget.text.trim();
    widget.onFinish(
      payday: _payday == _startPayday ? null : _payday,
      // By text: the field shows whole units, so an untouched one must not
      // round the centavos away.
      budget: text == _startBudget
          ? null
          : text.isEmpty
          ? 0
          : cutoffBudgetAmount(text, _currency),
    );
  }

  void _next() {
    // A second tap would act on a page that has not arrived yet.
    if (_controller.hasClients &&
        ((_controller.page ?? 0) - _page).abs() > 0.01) {
      return;
    }
    if (_isLast) {
      // Said here rather than dropped in silence; Skip still leaves it be.
      final text = _budget.text.trim();
      if (text.isNotEmpty &&
          text != _startBudget &&
          cutoffBudgetAmount(text, _currency) == null) {
        setState(() => _budgetError = 'Enter an amount, like 10000.');
        return;
      }
      _finish();
      return;
    }
    _goTo(_page + 1);
  }

  void _goTo(int page) {
    setState(() => _page = page);
    final duration = AppMotion.duration(context, AppMotion.page);
    if (duration == Duration.zero) {
      // Reduce motion: an animated scroll asserts a duration above zero.
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: duration,
        curve: AppMotion.emphasized,
      );
    }
  }

  @override
  void dispose() {
    IntroSound.close();
    _out.dispose();
    _controller.dispose();
    _budget.dispose();
    _keys.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leaving = widget.leaving;
    return IgnorePointer(
      ignoring: leaving,
      child: ExcludeSemantics(
        excluding: leaving,
        child: ExcludeFocus(
          excluding: leaving,
          child: Stack(
            children: [
              Positioned.fill(child: _screen()),
              if (_flies)
                Positioned.fill(
                  child: DotActor(
                    start: _landing,
                    beats: _flightHome,
                    color: context.colors.accent,
                    relay: _dot,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  late final _flightHome = [
    DotBeat.hop(_landing, time: _flight, arc: 70, hit: 0),
  ];

  DotSpot? _landing(RenderBox space) {
    final mark = widget.landing?.call();
    final box = mark != null && mark.mounted ? mark.findRenderObject() : null;
    if (box is! RenderBox || !box.hasSize) return null;
    return dotSpotIn(
      space,
      box,
      BrandMark.stopAt * box.size.width,
      BrandMark.stopRadius * box.size.width,
    );
  }

  Widget _screen() {
    final c = context.colors;
    return PopScope(
      canPop: _page == 0 || widget.leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_page - 1);
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): _next,
          const SingleActivator(LogicalKeyboardKey.escape): _skip,
        },
        child: Focus(
          focusNode: _keys,
          autofocus: true,
          child: AnimatedBuilder(
            animation: _out,
            // The words first, then what they were on.
            builder: (context, child) => Scaffold(
              backgroundColor: c.bg.withValues(alpha: c.bg.a * _gone(140, 340)),
              body: Opacity(opacity: _gone(0, 140), child: child),
            ),
            child: SafeArea(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PaperGridPainter(
                        lineColor: c.border.withValues(alpha: 0.25),
                      ),
                    ),
                  ),
                  Column(
                    children: [
                      Row(
                        children: [
                          if (_makesSound)
                            IconButton(
                              onPressed: () =>
                                  setState(() => _setSound(!_sound)),
                              tooltip: _sound
                                  ? 'Turn sound off'
                                  : 'Turn sound on',
                              color: c.muted,
                              iconSize: 20,
                              constraints: const BoxConstraints(
                                minWidth: 56,
                                minHeight: 44,
                              ),
                              icon: Icon(
                                _sound
                                    ? Icons.volume_up_rounded
                                    : Icons.volume_off_rounded,
                              ),
                            ),
                          const Spacer(),
                          TextButton(
                            onPressed: _skip,
                            style: TextButton.styleFrom(
                              foregroundColor: c.muted,
                              minimumSize: const Size(64, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                            ),
                            child: const Text('Skip'),
                          ),
                        ],
                      ),
                      Expanded(
                        child: NotificationListener<ScrollEndNotification>(
                          onNotification: _onStopped,
                          child: PageView(
                            controller: _controller,
                            onPageChanged: (index) {
                              setState(() => _page = index);
                              // Closes the keyboard; Enter and Escape keep
                              // working.
                              _keys.requestFocus();
                            },
                            children: [
                              for (final (i, page) in [
                                _welcomePage(),
                                _paydayPage(),
                                _budgetPage(),
                              ].indexed)
                                IntroPage(
                                  controller: _controller,
                                  index: i,
                                  active: i == _page,
                                  dot: _dot,
                                  child: page,
                                ),
                            ],
                          ),
                        ),
                      ),
                      _buildFooter(c),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A swipe can catch the pages on their way and take them back.
  bool _onStopped(ScrollEndNotification e) {
    if (e.metrics is PageMetrics) {
      final at = (e.metrics as PageMetrics).page!.round();
      if (at != _page) setState(() => _page = at);
    }
    return false;
  }

  Widget _pageBody(
    List<Widget> children, {
    CrossAxisAlignment align = CrossAxisAlignment.start,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(crossAxisAlignment: align, children: children),
        ),
      ),
    );
  }

  /// A setup page's heading and the one line of why; the first time, they
  /// come in one after the other.
  List<Widget> _heading(String title, String line, {required bool play}) {
    final c = context.colors;
    return [
      IntroFade(
        child: IntroWords(
          title,
          play: play,
          delay: const Duration(milliseconds: 120),
          style: TextStyle(
            fontSize: AppType.t22,
            fontWeight: FontWeight.w600,
            color: c.fg,
          ),
        ),
      ),
      const SizedBox(height: 8),
      IntroFade(
        child: IntroWords(
          line,
          play: play,
          byWord: false,
          delay: const Duration(milliseconds: 300),
          style: TextStyle(
            fontSize: AppType.t13_5,
            height: 1.5,
            color: c.muted,
          ),
        ),
      ),
      const SizedBox(height: 20),
    ];
  }

  // -- Page 1: welcome --------------------------------------------------------

  Widget _welcomePage() {
    return _pageBody(align: CrossAxisAlignment.center, [
      WelcomeIntro(play: !_welcomed, onPlay: () => _welcomed = true),
    ]);
  }

  // -- Page 2: payday ---------------------------------------------------------

  Widget _paydayPage() {
    return _pageBody([
      ..._heading('When’s payday?', 'Home counts down to it.', play: !_walked),
      IntroFade(
        child: PaydayPicker(
          initial: _startPayday,
          value: _payday,
          now: _now,
          onChanged: (p) => setState(() => _payday = p),
        ),
      ),
      const SizedBox(height: 14),
      PaydayWalk(
        settings: _payday,
        now: _now,
        play: !_walked,
        onPlay: () => _walked = true,
      ),
    ]);
  }

  // -- Page 3: budget ---------------------------------------------------------

  Widget _budgetPage() {
    return _pageBody([
      ..._heading(
        'Budget until payday',
        'Optional. Home shows what’s left, and how much that is a day.',
        play: !_dialled,
      ),
      BudgetDial(
        controller: _budget,
        currency: _currency,
        cutoffDays: cutoffFor(_payday, _now).totalDays,
        error: _budgetError,
        onChanged: (_) {
          if (_budgetError != null) setState(() => _budgetError = null);
        },
        play: !_dialled,
        onPlay: () => _dialled = true,
      ),
    ]);
  }

  // -- Footer -----------------------------------------------------------------

  Widget _buildFooter(AppColors c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
      child: Row(
        children: [
          Semantics(
            container: true,
            label: 'Page ${_page + 1} of $_pageCount',
            excludeSemantics: true,
            child: Row(
              children: List.generate(_pageCount, (index) {
                return AnimatedContainer(
                  duration: AppMotion.duration(context, AppMotion.base),
                  curve: AppMotion.emphasized,
                  margin: const EdgeInsets.only(right: 6),
                  width: index == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: index == _page ? c.accent : c.border,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                );
              }),
            ),
          ),
          const Spacer(),
          FilledButton(
            onPressed: _next,
            style: FilledButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: c.onAccent,
              minimumSize: const Size(64, 44),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            child: EaseSize(
              duration: AppMotion.base,
              curve: AppMotion.effects,
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: AppMotion.duration(context, AppMotion.base),
                transitionBuilder: _sharpen,
                // As wide as the new label, with the old one going over it.
                layoutBuilder: (current, previous) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final p in previous) Positioned(left: 0, child: p),
                    ?current,
                  ],
                ),
                child: _label(_isLast),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(bool last) => Row(
    key: ValueKey(last),
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        last ? 'Get started' : 'Next',
        style: const TextStyle(
          fontSize: AppType.t13_5,
          fontWeight: FontWeight.w600,
        ),
      ),
      if (!last) ...[
        const SizedBox(width: 6),
        const Icon(Icons.arrow_forward, size: 16),
      ],
    ],
  );

  /// One label blurring into the other.
  static Widget _sharpen(Widget child, Animation<double> seen) =>
      AnimatedBuilder(
        animation: seen,
        child: child,
        builder: (context, child) => Opacity(
          opacity: seen.value.clamp(0.0, 1.0),
          child: ImageFiltered(
            enabled: seen.value < 1,
            imageFilter: ui.ImageFilter.blur(
              sigmaX: 4 * (1 - seen.value),
              sigmaY: 4 * (1 - seen.value),
              tileMode: TileMode.decal,
            ),
            child: child,
          ),
        ),
      );
}

class _PaperGridPainter extends CustomPainter {
  final Color lineColor;

  _PaperGridPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.5;

    const spacing = 24.0;

    double x = 0;
    while (x <= size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      x += spacing;
    }
    double y = 0;
    while (y <= size.height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      y += spacing;
    }
  }

  @override
  bool shouldRepaint(covariant _PaperGridPainter old) =>
      old.lineColor != lineColor;
}
