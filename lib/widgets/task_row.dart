import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/task_dates.dart';
import 'land_glow.dart';

/// The one task vocabulary used everywhere a checklist line appears — Home,
/// an open list, the Tasks view. Ticking is the app's most frequent small win,
/// so it answers with motion (docs/VISUAL-IDENTITY.md, "Tick"): the circle
/// squeezes and pops back on a spring, fills with the accent, the check draws
/// itself, and the label's strike draws left to right.

const Duration _fade = Duration(milliseconds: 160);
const Duration _checkDraw = Duration(milliseconds: 220);
const Duration _strikeDraw = Duration(milliseconds: 250);

/// Round checkbox: accent when done, a drawn check, a spring pop.
class TaskCheck extends StatefulWidget {
  final bool done;
  final VoidCallback onTap;
  final double size;
  final String? semanticsLabel;

  const TaskCheck({
    super.key,
    required this.done,
    required this.onTap,
    this.size = 22,
    this.semanticsLabel,
  });

  @override
  State<TaskCheck> createState() => _TaskCheckState();
}

class _TaskCheckState extends State<TaskCheck> with TickerProviderStateMixin {
  // Unbounded: the spring overshoots past 1 on its way back.
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: _checkDraw,
    value: widget.done ? 1 : 0,
  );

  late final CurvedAnimation _drawCurve = CurvedAnimation(
    parent: _draw,
    curve: AppMotion.effects,
  );

  @override
  void didUpdateWidget(TaskCheck old) {
    super.didUpdateWidget(old);
    if (old.done == widget.done) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _draw.value = widget.done ? 1 : 0;
      return;
    }
    if (widget.done) {
      _draw.forward(from: 0);
      _pop(0.82);
    } else {
      _draw.animateBack(0, duration: _fade, curve: AppMotion.effects);
      _pop(0.92);
    }
  }

  /// Squeeze to [to] in 90 ms, then spring back to 1 (fast spatial).
  Future<void> _pop(double to) async {
    await _scale.animateTo(
      to,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    _scale.animateWith(SpringSimulation(AppMotion.fastSpatial, to, 1, 0));
  }

  @override
  void dispose() {
    _scale.dispose();
    _drawCurve.dispose();
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final size = widget.size;
    return Semantics(
      button: true,
      checked: widget.done,
      label: widget.semanticsLabel,
      excludeSemantics: true,
      child: InkResponse(
        onTap: () {
          widget.done
              ? HapticFeedback.selectionClick()
              : HapticFeedback.lightImpact();
          widget.onTap();
        },
        radius: 22,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: ScaleTransition(
              scale: _scale,
              child: AnimatedContainer(
                duration: reduce ? Duration.zero : AppMotion.effectsDuration,
                curve: AppMotion.effects,
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.done ? c.accent : Colors.transparent,
                  border: Border.all(
                    color: widget.done
                        ? c.accent
                        : c.muted.withValues(alpha: 0.75),
                    width: 1.6,
                  ),
                ),
                child: CustomPaint(
                  painter: _CheckPainter(
                    progress: _drawCurve,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A check mark drawn from its short stroke into its long one.
class _CheckPainter extends CustomPainter {
  final Animation<double> progress;
  final Color color;

  _CheckPainter({required this.progress, required this.color})
    : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0) return;
    final w = size.width;
    final path = Path()
      ..moveTo(w * 0.27, w * 0.52)
      ..lineTo(w * 0.44, w * 0.68)
      ..lineTo(w * 0.74, w * 0.36);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * t.clamp(0.0, 1.0)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.color != color || old.progress != progress;
}

/// Task text whose strike draws left to right, line by line, when it is
/// done, instead of appearing all at once.
class StrikeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final bool done;
  final Color strikeColor;

  const StrikeText({
    super.key,
    required this.text,
    required this.style,
    required this.done,
    required this.strikeColor,
  });

  @override
  State<StrikeText> createState() => _StrikeTextState();
}

class _StrikeTextState extends State<StrikeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _strikeDraw,
    value: widget.done ? 1 : 0,
  );

  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _c,
    curve: AppMotion.effects,
  );

  @override
  void didUpdateWidget(StrikeText old) {
    super.didUpdateWidget(old);
    if (old.done == widget.done) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = widget.done ? 1 : 0;
    } else if (widget.done) {
      _c.forward(from: 0);
    } else {
      _c.animateBack(0, duration: _fade, curve: AppMotion.effects);
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final dir = Directionality.of(context);
    return CustomPaint(
      foregroundPainter: _StrikePainter(
        progress: _curve,
        text: widget.text,
        style: widget.style,
        scaler: scaler,
        direction: dir,
        color: widget.strikeColor,
      ),
      child: AnimatedDefaultTextStyle(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.effectsDuration,
        curve: AppMotion.effects,
        style: widget.style,
        child: Text(widget.text),
      ),
    );
  }
}

class _StrikePainter extends CustomPainter {
  final Animation<double> progress;
  final String text;
  final TextStyle style;
  final TextScaler scaler;
  final TextDirection direction;
  final Color color;

  _StrikePainter({
    required this.progress,
    required this.text,
    required this.style,
    required this.scaler,
    required this.direction,
    required this.color,
  }) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0) return;
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: size.width);
    final lines = tp.computeLineMetrics();
    tp.dispose();
    final total = lines.fold<double>(0, (a, l) => a + l.width);
    var left = total * t;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4;
    for (final l in lines) {
      if (left <= 0) break;
      final w = left < l.width ? left : l.width;
      // Mid x-height, a touch above the line's centre.
      final y = l.baseline - l.ascent * 0.32;
      canvas.drawLine(Offset(l.left, y), Offset(l.left + w, y), paint);
      left -= l.width;
    }
  }

  @override
  bool shouldRepaint(_StrikePainter old) =>
      old.text != text ||
      old.style != style ||
      old.color != color ||
      old.progress != progress;
}

/// One checklist line: check · label · optional quiet meta on the right.
/// [label] replaces the text (the editor swaps in an inline field).
///
/// A date stored on the line ("Call the dentist — Thu, Dec 10, 2 PM") is
/// lifted out of the title into a meta line above it ("Today · 2:00 PM"),
/// warning-coloured once it has passed. The stored text is unchanged.
class TaskRow extends StatelessWidget {
  final bool done;
  final VoidCallback onToggle;
  final String text;
  final Widget? label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? meta;
  final bool dense;

  /// What "today" is for the date meta; the clock when null (tests pin it).
  final DateTime? now;

  const TaskRow({
    super.key,
    required this.done,
    required this.onToggle,
    required this.text,
    this.label,
    this.onTap,
    this.onLongPress,
    this.meta,
    this.dense = false,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final split = splitTaskDate(text, now ?? DateTime.now());
    final when = label == null && split.when != null
        ? taskWhenMeta(split.when!, now ?? DateTime.now())
        : null;
    final shown = when == null ? text : split.text;
    Widget body =
        label ??
        StrikeText(
          text: shown.isEmpty ? 'Untitled task' : shown,
          done: done,
          style: taskTextStyle(
            context,
            done: done,
            dense: dense,
            strike: false,
          ),
          strikeColor: c.muted,
        );
    if (when != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            when.text,
            style: TextStyle(
              fontSize: AppType.t12,
              height: 1.3,
              color: when.overdue && !done ? c.warning : c.muted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          body,
        ],
      );
    }
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: dense ? 44 : 48),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          TaskCheck(
            done: done,
            onTap: onToggle,
            semanticsLabel: done ? 'Mark $shown not done' : 'Complete $shown',
          ),
          const SizedBox(width: 4),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onLongPress: onLongPress,
              onSecondaryTap: onLongPress,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: body,
              ),
            ),
          ),
          if (meta != null) ...[
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(
                meta!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.t12, color: c.muted),
              ),
            ),
          ],
        ],
      ),
    );
    return LandGlow(landedKey: shown, child: row);
  }
}

TextStyle taskTextStyle(
  BuildContext context, {
  required bool done,
  bool dense = false,
  // False when the caller draws its own animated strike (StrikeText).
  bool strike = true,
}) {
  final c = context.colors;
  return TextStyle(
    fontSize: dense ? AppType.t13_5 : AppType.t15,
    height: 1.35,
    fontWeight: done ? FontWeight.w400 : FontWeight.w500,
    color: done ? c.muted : c.fg,
    decoration: done && strike
        ? TextDecoration.lineThrough
        : TextDecoration.none,
    decorationColor: c.muted,
  );
}

/// The "add a task" line, in the same shape as a task row: a quiet plus in
/// the check column, a borderless field, Enter adds and keeps you typing.
class TaskAddRow extends StatefulWidget {
  final ValueChanged<String> onSubmit;
  final String hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool dense;

  const TaskAddRow({
    super.key,
    required this.onSubmit,
    this.hint = 'Add a task',
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.dense = false,
  });

  @override
  State<TaskAddRow> createState() => _TaskAddRowState();
}

class _TaskAddRowState extends State<TaskAddRow> {
  late final TextEditingController _ctrl =
      widget.controller ?? TextEditingController();
  late final FocusNode _focus = widget.focusNode ?? FocusNode();

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_changed);
    if (widget.controller == null) _ctrl.dispose();
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    widget.onSubmit(text);
    _ctrl.clear();
    // Stay in the field: adding several tasks is one motion, not several.
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasText = _ctrl.text.trim().isNotEmpty;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: widget.dense ? 44 : 48),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Icon(Icons.add_rounded, size: 22, color: c.muted),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TextField(
              controller: _ctrl,
              focusNode: _focus,
              autofocus: widget.autofocus,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              // A tap elsewhere ends the edit; otherwise the caret lingers after
              // the keyboard is dismissed.
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              style: taskTextStyle(context, done: false, dense: widget.dense),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                hintText: widget.hint,
                hintStyle: taskTextStyle(
                  context,
                  done: false,
                  dense: widget.dense,
                ).copyWith(color: c.muted),
              ),
            ),
          ),
          AnimatedOpacity(
            duration: reduce ? Duration.zero : _fade,
            opacity: hasText ? 1 : 0,
            child: IgnorePointer(
              ignoring: !hasText,
              child: IconButton(
                tooltip: 'Add task',
                onPressed: _submit,
                icon: Icon(
                  Icons.keyboard_return_rounded,
                  size: 20,
                  color: c.muted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The done line: "✓ 2 done · Buy eggs, Call the dentist". Finished tasks
/// fold into it on their own, so open work is all the list shows; tapping it
/// is only for looking back.
class TaskCompletedToggle extends StatelessWidget {
  final int count;
  final bool expanded;
  final VoidCallback onToggle;

  /// The finished tasks' titles, newest first; listed after the count.
  final List<String> names;

  const TaskCompletedToggle({
    super.key,
    required this.count,
    required this.expanded,
    required this.onToggle,
    this.names = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final list = names
        .map((n) => splitTaskDate(n, DateTime.now()).text)
        .where((n) => n.trim().isNotEmpty)
        .join(', ');
    return Semantics(
      button: true,
      label: '$count done, ${expanded ? 'hide' : 'show'}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              Icon(Icons.check_rounded, size: 16, color: c.accent),
              const SizedBox(width: 6),
              // Flexible: the desktop Tasks column animates its width when a
              // list opens, and a fixed label overflowed mid-transition.
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$count done',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.fg.withValues(alpha: 0.75),
                        ),
                      ),
                      if (list.isNotEmpty && !expanded)
                        TextSpan(text: ' · $list'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
                ),
              ),
              if (expanded)
                Text(
                  'Hide',
                  style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
