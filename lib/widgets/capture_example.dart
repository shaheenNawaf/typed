part of 'voice_memo_sheet.dart';

/// One line and what it becomes, made by the real sorter. The clock is
/// fixed, so it reads the same at any hour.
class CaptureExample extends StatelessWidget {
  const CaptureExample({super.key});

  static const line = 'Call Mama at 3, spent 180 on lunch';
  static final _at = DateTime(2026, 1, 5, 9);
  static final _capture = guessCapture(line, now: _at);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tasks = _capture.besideMoney;
    final spends = _capture.spends;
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
            _LitText(
              span: TextSpan(children: _litSpans(line, c)),
              marks: _litMarks(line, c),
              style: TextStyle(
                fontSize: AppType.t22,
                height: 1.45,
                letterSpacing: 0.25,
                color: c.fg,
              ),
            ),
            const SizedBox(height: 8),
            const _CardLabel('TASK'),
            for (var i = 0; i < tasks.length; i++)
              _ResultCard(
                key: ValueKey('example-task-$i'),
                index: 0,
                child: _CardBody(
                  icon: taskIcon(tasks[i].text),
                  tint: c.accent,
                  title: tasks[i].text,
                  subtitle: tasks[i].when == null
                      ? 'Any time'
                      : taskWhenMeta(tasks[i].when!, _at).text,
                ),
              ),
            const SizedBox(height: 4),
            const _CardLabel('MONEY'),
            for (var i = 0; i < spends.length; i++)
              _ResultCard(
                key: ValueKey('example-money-$i'),
                index: 0,
                child: _CardBody(
                  icon: categoryIcon(spends[i].category),
                  tint: c.income,
                  title: _spendTitle(spends[i]),
                  subtitle: '${spends[i].category} · Today',
                  trailing: '₱${spends[i].amount}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
