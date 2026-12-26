import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/cutoff.dart';
import '../widgets/brand_mark.dart';
import '../widgets/payday_sheets.dart';
import '../widgets/voice_memo_sheet.dart' show CaptureExample;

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

  const OnboardingScreen({
    super.key,
    required this.onFinish,
    this.initialPayday = PaydaySettings.standard,
    this.initialBudget,
    this.currency = 'PHP',
    this.now,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  final _keys = FocusNode();
  int _page = 0;

  late final PaydaySettings _startPayday;
  late PaydaySettings _payday;
  late final String _startBudget;
  late final TextEditingController _budget;
  late final String _currency;
  late final DateTime _now;
  bool _finished = false;
  String? _budgetError;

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
    // [_page] changes halfway through a slide: a second tap would act on a
    // page that has not arrived yet.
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
    _controller.dispose();
    _budget.dispose();
    _keys.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_page - 1);
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): _next,
          const SingleActivator(LogicalKeyboardKey.escape): _finish,
        },
        child: Focus(
          focusNode: _keys,
          autofocus: true,
          child: Scaffold(
            backgroundColor: c.bg,
            body: SafeArea(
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
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _finish,
                          style: TextButton.styleFrom(
                            foregroundColor: c.muted,
                            minimumSize: const Size(64, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                          ),
                          child: const Text('Skip'),
                        ),
                      ),
                      Expanded(
                        child: PageView(
                          controller: _controller,
                          onPageChanged: (index) {
                            setState(() => _page = index);
                            // Closes the keyboard; Enter and Escape keep
                            // working.
                            _keys.requestFocus();
                          },
                          children: [
                            _welcomePage(),
                            _paydayPage(),
                            _budgetPage(),
                          ],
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

  /// A setup page's heading and the one line of why.
  List<Widget> _heading(String title, String line) {
    final c = context.colors;
    return [
      Text(
        title,
        style: TextStyle(
          fontSize: AppType.t22,
          fontWeight: FontWeight.w600,
          color: c.fg,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        line,
        style: TextStyle(fontSize: AppType.t13_5, height: 1.5, color: c.muted),
      ),
      const SizedBox(height: 20),
    ];
  }

  // -- Page 1: welcome --------------------------------------------------------

  Widget _welcomePage() {
    final c = context.colors;
    return _pageBody(align: CrossAxisAlignment.center, [
      BrandMark(size: 56, fg: c.fg, accent: c.accent),
      const SizedBox(height: 24),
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
        style: TextStyle(fontSize: AppType.t15, height: 1.5, color: c.fg),
      ),
      const SizedBox(height: 20),
      const CaptureExample(),
      const SizedBox(height: 20),
      Text(
        'No account. Everything stays on this device.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: AppType.t13_5, height: 1.5, color: c.muted),
      ),
    ]);
  }

  // -- Page 2: payday ---------------------------------------------------------

  Widget _paydayPage() {
    return _pageBody([
      ..._heading('When’s payday?', 'Home counts down to it.'),
      PaydayPicker(
        initial: _startPayday,
        value: _payday,
        now: _now,
        onChanged: (p) => setState(() => _payday = p),
      ),
    ]);
  }

  // -- Page 3: budget ---------------------------------------------------------

  Widget _budgetPage() {
    return _pageBody([
      ..._heading(
        'Budget until payday',
        'Optional. Home shows what’s left, and how much that is a day.',
      ),
      CutoffBudgetField(
        controller: _budget,
        currency: _currency,
        cutoffDays: cutoffFor(_payday, _now).totalDays,
        error: _budgetError,
        onChanged: (_) {
          if (_budgetError != null) setState(() => _budgetError = null);
        },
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isLast ? 'Get started' : 'Next',
                  style: const TextStyle(
                    fontSize: AppType.t13_5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (!_isLast) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.arrow_forward, size: 16),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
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
