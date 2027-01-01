part of 'voice_memo_sheet.dart';

/// The voice sheet, typed: the same large lit words, cards and round keys,
/// with a keyboard instead of the microphone. The line sorts itself
/// ([guessCapture]); the row between the keys changes the kind.
class TypeSheet extends StatefulWidget {
  final String currencySymbol;
  final void Function(List<VoiceTask> tasks, List<VoiceSpend> spends)
  onAddTasks;
  final ValueChanged<List<VoiceSpend>> onLogSpends;
  final ValueChanged<String> onSaveNote;

  /// The line is a habit: carries on in the habit sheet. Null leaves the
  /// choice out.
  final ValueChanged<String>? onHabit;

  /// Words and a kind brought over from the habit sheet.
  final String initialText;
  final CaptureKind? initialKind;

  const TypeSheet({
    super.key,
    required this.currencySymbol,
    required this.onAddTasks,
    required this.onLogSpends,
    required this.onSaveNote,
    this.onHabit,
    this.initialText = '',
    this.initialKind,
  });

  static Future<void> show(
    BuildContext context, {
    required String currencySymbol,
    required void Function(List<VoiceTask>, List<VoiceSpend>) onAddTasks,
    required ValueChanged<List<VoiceSpend>> onLogSpends,
    required ValueChanged<String> onSaveNote,
    ValueChanged<String>? onHabit,
    String initialText = '',
    CaptureKind? initialKind,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.panel),
      ),
    ),
    builder: (_) => TypeSheet(
      currencySymbol: currencySymbol,
      onAddTasks: onAddTasks,
      onLogSpends: onLogSpends,
      onSaveNote: onSaveNote,
      onHabit: onHabit,
      initialText: initialText,
      initialKind: initialKind,
    ),
  );

  @override
  State<TypeSheet> createState() => _TypeSheetState();
}

class _TypeSheetState extends State<TypeSheet> {
  final _ctrl = _LitController();
  String _for = '';
  TypedCapture? _guess;
  CaptureKind? _picked;

  /// Entries whose type was switched by hand, by their place in the line.
  /// One lasts as long as that amount does.
  final _switched = <int, VoiceSpend>{};

  CaptureKind? get _kind => _guess == null ? null : _picked ?? _guess!.kind;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_read);
    if (widget.initialText.isNotEmpty) {
      _picked = widget.initialKind;
      _ctrl.text = widget.initialText;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _read() {
    final text = _ctrl.text.trim();
    if (text == _for) return;
    setState(() {
      _for = text;
      _guess = text.isEmpty ? null : guessCapture(text);
      if (_guess == null || !_guess!.choices.contains(_picked)) _picked = null;
      final now = _guess?.spends ?? const <VoiceSpend>[];
      _switched.removeWhere(
        (i, s) => i >= now.length || now[i].amount != s.amount,
      );
    });
  }

  /// The guessed money, with what was switched by hand. The words may have
  /// grown since, so only the type is kept.
  List<VoiceSpend> get _spends => [
    for (final (i, s) in (_guess?.spends ?? const <VoiceSpend>[]).indexed)
      _switched[i] == null || _switched[i]!.type == s.type
          ? s
          : s.switchedTo(_switched[i]!.type),
  ];

  void _switch(int i) {
    HapticFeedback.selectionClick();
    setState(() {
      final s = _spends[i];
      _switched[i] = s.switchedTo(nextMoneyType(s.type));
    });
  }

  void _save() {
    final g = _guess;
    if (g == null) return;
    HapticFeedback.lightImpact();
    Navigator.of(context).pop();
    switch (_kind!) {
      case CaptureKind.task:
        widget.onAddTasks(g.tasks, const []);
      case CaptureKind.money:
        widget.onLogSpends(_spends);
      case CaptureKind.both:
        widget.onAddTasks(g.besideMoney, _spends);
      case CaptureKind.note:
        widget.onSaveNote(_ctrl.text.trim());
    }
  }

  String get _saveLabel => switch (_kind) {
    CaptureKind.task => 'Add task',
    CaptureKind.money => 'Log money',
    CaptureKind.both => 'Add task and log money',
    CaptureKind.note || null => 'Save note',
  };

  String _summary(int tasks, List<VoiceSpend> spends) {
    if (_kind == null) return 'New';
    if (_kind == CaptureKind.note) return 'Got it: 1 note';
    return _gotIt(tasks, spends) ?? 'New';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final g = _guess;
    final kind = _kind;
    final tasks = switch (kind) {
      CaptureKind.task => g!.tasks,
      CaptureKind.both => g!.besideMoney,
      _ => const <VoiceTask>[],
    };
    final spends = kind == CaptureKind.money || kind == CaptureKind.both
        ? _spends
        : const <VoiceSpend>[];
    // Spaced as the voice sheet's words; the field's default is wider.
    final style = TextStyle(
      fontSize: AppType.t22,
      height: 1.45,
      letterSpacing: 0.25,
      color: c.fg,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: c.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  _summary(tasks.length, spends),
                  style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
                ),
              ),
              const SizedBox(height: 12),
              // The words and their cards scroll together when the keyboard
              // leaves little room; the keys below always stay in reach.
              Flexible(
                child: SingleChildScrollView(
                  // Room for the tint around a word at the edge.
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        // The rounded tints sit under the words, painted by the voice
                        // sheet's own text; the field on top draws the words.
                        child: Stack(
                          children: [
                            ExcludeSemantics(
                              child: ListenableBuilder(
                                listenable: _ctrl,
                                builder: (context, _) => Padding(
                                  // The field keeps this much for its caret.
                                  padding: const EdgeInsets.only(right: 3),
                                  child: _LitText(
                                    span: TextSpan(
                                      children: [
                                        TextSpan(
                                          children: _ctrl.lit(c, hidden: true),
                                        ),
                                      ],
                                    ),
                                    marks: _litMarks(_ctrl.text, c),
                                    style: style,
                                  ),
                                ),
                              ),
                            ),
                            CallbackShortcuts(
                              bindings: {
                                // Shift+Enter breaks a line; Enter alone saves.
                                const SingleActivator(LogicalKeyboardKey.enter):
                                    _save,
                              },
                              child: TextField(
                                controller: _ctrl,
                                autofocus: true,
                                minLines: 1,
                                maxLines: null,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _save(),
                                cursorColor: c.accent,
                                style: style,
                                decoration: InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                  hintText: 'What’s on your mind?',
                                  hintStyle: style.copyWith(color: c.muted),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      EaseSize(
                        duration: AppMotion.fast,
                        alignment: Alignment.topCenter,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (tasks.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              _CardLabel(tasks.length == 1 ? 'TASK' : 'TASKS'),
                              for (var i = 0; i < tasks.length; i++)
                                _ResultCard(
                                  key: ValueKey('typed-task-$i'),
                                  index: 0,
                                  child: _CardBody(
                                    icon: taskIcon(tasks[i].text),
                                    tint: c.accent,
                                    title: tasks[i].text,
                                    subtitle: tasks[i].when == null
                                        ? 'Any time'
                                        : taskWhenMeta(
                                            tasks[i].when!,
                                            DateTime.now(),
                                          ).text,
                                  ),
                                ),
                            ],
                            if (spends.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              const _CardLabel('MONEY'),
                              for (var i = 0; i < spends.length; i++)
                                _ResultCard(
                                  key: ValueKey('typed-money-$i'),
                                  index: 0,
                                  child: _CardBody(
                                    // Switching must not drop the keyboard.
                                    dot: TextFieldTapRegion(
                                      child: _MoneyDot(
                                        type: spends[i].type,
                                        category: spends[i].category,
                                        onSwitch: () => _switch(i),
                                      ),
                                    ),
                                    icon: categoryIcon(spends[i].category),
                                    tint: c.income,
                                    title: _spendTitle(spends[i]),
                                    subtitle: _moneyMeta(
                                      spends[i].category,
                                      spends[i].type,
                                    ),
                                    trailing:
                                        '${spends[i].type == 'income' ? '+' : ''}'
                                        '${widget.currencySymbol}${spends[i].amount}',
                                  ),
                                ),
                            ],
                            if (kind == CaptureKind.note) ...[
                              const SizedBox(height: 4),
                              const _CardLabel('NOTE'),
                              _ResultCard(
                                key: const ValueKey('typed-note'),
                                index: 0,
                                child: _CardBody(
                                  icon: Icons.edit_note_rounded,
                                  tint: c.muted,
                                  title: _for,
                                  subtitle: 'Saved as written',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _RoundKey(
                    icon: Icons.close_rounded,
                    tooltip: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: g == null
                        ? const SizedBox(height: 44)
                        // Changing the kind must not drop the keyboard.
                        : TextFieldTapRegion(
                            child: Center(
                              // One row, whatever the text size.
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: QuietChoice(
                                  value: kind!.name,
                                  onChanged: (v) {
                                    if (v == 'habit') {
                                      Navigator.of(context).pop();
                                      widget.onHabit!(_for);
                                      return;
                                    }
                                    setState(
                                      () => _picked = CaptureKind.values.byName(
                                        v,
                                      ),
                                    );
                                  },
                                  options: {
                                    for (final k in g.choices) ...{
                                      // Between the two, as in its own sheet.
                                      if (k == CaptureKind.note &&
                                          widget.onHabit != null)
                                        'habit': 'Habit',
                                      k.name: switch (k) {
                                        CaptureKind.task => 'Task',
                                        CaptureKind.money => 'Money',
                                        CaptureKind.both => 'Both',
                                        CaptureKind.note => 'Note',
                                      },
                                    },
                                  },
                                ),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  _RoundKey(
                    icon: Icons.check_rounded,
                    tooltip: _saveLabel,
                    primary: true,
                    lit: g != null,
                    onPressed: _save,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The small capitals over a group of result cards.
class _CardLabel extends StatelessWidget {
  final String text;

  const _CardLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 4, 0, 6),
    child: Text(
      text,
      style: TextStyle(
        fontSize: AppType.t11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.9,
        color: context.colors.muted,
      ),
    ),
  );
}

String _spendTitle(VoiceSpend e) {
  final t = e.note.trim().isEmpty ? e.category : e.note.trim();
  return t.isEmpty ? 'Money' : '${t[0].toUpperCase()}${t.substring(1)}';
}

/// Typed words light up as spoken ones do: money green, days and times in
/// the accent.
class _LitController extends TextEditingController {
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) => TextSpan(style: style, children: lit(context.colors));

  List<TextSpan> lit(AppColors c, {bool hidden = false}) =>
      _litSpans(text, c, hidden: hidden);
}

/// [text] with each understood phrase in its colour; [hidden] leaves only
/// the layout, for the tints painted under a field.
///
/// With [upTo], a phrase only lights up once it has been typed to its end.
List<TextSpan> _litSpans(
  String text,
  AppColors c, {
  bool hidden = false,
  int? upTo,
}) {
  final clear = hidden ? const TextStyle(color: Colors.transparent) : null;
  final spans = <TextSpan>[];
  var at = 0;
  for (final h in voiceHighlights(text)) {
    if (h.start > at) {
      spans.add(TextSpan(text: text.substring(at, h.start), style: clear));
    }
    final tint = h.mark == VoiceMark.money ? c.income : c.accent;
    spans.add(
      TextSpan(
        text: text.substring(h.start, h.end),
        style: TextStyle(
          color: hidden
              ? Colors.transparent
              : upTo != null && h.end > upTo
              ? c.fg
              : Color.lerp(tint, c.fg, 0.35),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    at = h.end;
  }
  if (at < text.length) {
    spans.add(TextSpan(text: text.substring(at), style: clear));
  }
  return spans;
}

/// The rounded tint behind each understood phrase of [text].
List<(int, int, Color)> _litMarks(String text, AppColors c) => [
  for (final h in voiceHighlights(text))
    (
      h.start,
      h.end,
      (h.mark == VoiceMark.money ? c.income : c.accent).withValues(alpha: 0.2),
    ),
];
