part of 'voice_memo_sheet.dart';

/// How far the example has got, and where its parts are, for the dot that
/// types it out (welcome_intro.dart).
class CaptureProgress {
  /// Letters of [CaptureExample.line] typed so far.
  final int typed;
  final bool task;
  final bool money;

  /// Around the line, and around each result's round icon.
  final GlobalKey line;
  final GlobalKey taskIcon;
  final GlobalKey moneyIcon;

  const CaptureProgress({
    required this.typed,
    required this.task,
    required this.money,
    required this.line,
    required this.taskIcon,
    required this.moneyIcon,
  });
}

/// One line and what it becomes, made by the real sorter. The clock is
/// fixed, so it reads the same at any hour. Whole by default; with
/// [progress], only as far as it has got, in the same space.
class CaptureExample extends StatelessWidget {
  final CaptureProgress? progress;

  const CaptureExample({super.key, this.progress});

  static const line = 'Call Mama at 3, spent 180 on lunch';
  static final _at = DateTime(2026, 1, 5, 9);
  static final _capture = guessCapture(line, now: _at);

  /// Where each understood phrase of [line] sits: "at 3", then "180".
  static List<({int start, int end, bool money})> get phrases => [
    for (final h in voiceHighlights(line))
      (start: h.start, end: h.end, money: h.mark == VoiceMark.money),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tasks = _capture.besideMoney;
    final spends = _capture.spends;
    final p = progress;
    final typed = p?.typed ?? line.length;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label:
          'Example. “$line” becomes a task, Call Mama, today at 3 PM, and '
          'an expense, Lunch, 180 pesos.',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(AppRadius.panel),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            KeyedSubtree(
              key: p?.line,
              child: _LitText(
                span: TextSpan(children: _litSpans(line, c, upTo: typed)),
                marks: [
                  for (final m in _litMarks(line, c))
                    if (m.$2 <= typed) m,
                ],
                shown: p == null ? null : typed,
                style: TextStyle(
                  fontSize: AppType.t22,
                  height: 1.45,
                  letterSpacing: 0.25,
                  color: c.fg,
                ),
              ),
            ),
            const SizedBox(height: 8),
            _Result(
              shown: p?.task ?? true,
              label: 'Task',
              cards: [
                for (var i = 0; i < tasks.length; i++)
                  _CardBody(
                    dot: KeyedSubtree(
                      key: i == 0 ? p?.taskIcon : null,
                      child: _KindDot(
                        icon: taskIcon(tasks[i].text),
                        tint: c.accent,
                      ),
                    ),
                    icon: taskIcon(tasks[i].text),
                    tint: c.accent,
                    title: tasks[i].text,
                    subtitle: tasks[i].when == null
                        ? 'Any time'
                        : taskWhenMeta(tasks[i].when!, _at).text,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            _Result(
              shown: p?.money ?? true,
              label: 'Money',
              cards: [
                for (var i = 0; i < spends.length; i++)
                  _CardBody(
                    dot: KeyedSubtree(
                      key: i == 0 ? p?.moneyIcon : null,
                      child: _KindDot(
                        icon: categoryIcon(spends[i].category),
                        tint: c.income,
                      ),
                    ),
                    icon: categoryIcon(spends[i].category),
                    tint: c.income,
                    title: _spendTitle(spends[i]),
                    subtitle: '${spends[i].category} · Today',
                    trailing: '₱${spends[i].amount}',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A label and its cards: an empty, faint place until [shown].
class _Result extends StatelessWidget {
  final bool shown;
  final String label;
  final List<Widget> cards;

  const _Result({
    required this.shown,
    required this.label,
    required this.cards,
  });

  @override
  Widget build(BuildContext context) {
    final time = AppMotion.duration(context, AppMotion.effectsDuration);
    return AnimatedOpacity(
      opacity: shown ? 1 : 0.4,
      duration: time,
      curve: AppMotion.effects,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardLabel(label),
          for (final card in cards)
            _ResultCard(
              index: 0,
              child: AnimatedOpacity(
                opacity: shown ? 1 : 0,
                duration: AppMotion.duration(context, AppMotion.fast),
                curve: AppMotion.effects,
                child: card,
              ),
            ),
        ],
      ),
    );
  }
}
