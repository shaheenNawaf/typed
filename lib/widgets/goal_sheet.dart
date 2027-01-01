part of 'voice_memo_sheet.dart';

/// What the goal sheet hands back.
class GoalDraft {
  final String verb;
  final int target;
  final String unit;
  final DateTime due;

  /// The habit that moves it; null when it is added to by hand.
  final String? habitId;
  final int step;
  final HabitHue hue;

  /// How much is done already; only when changing a goal.
  final int? soFar;

  const GoalDraft({
    required this.verb,
    required this.target,
    required this.unit,
    required this.due,
    required this.habitId,
    required this.step,
    required this.hue,
    this.soFar,
  });

  /// "Read 24 books"; without a unit the words stand alone.
  String get title => unit.isEmpty ? verb : '$verb ${grouped(target)} $unit';
}

enum _GoalSlot { verb, amount, unit }

/// A goal is a sentence too: "Read 2,000 pages by Jun 30." Under it, what
/// moves it (a habit's done days, or a tap on +) and by how much, so a book
/// goal never fills up because of ten pages a night.
class GoalSheet extends StatefulWidget {
  /// The goal being changed; null for a new one.
  final Goal? goal;
  final List<Habit> habits;
  final DateTime now;

  /// The colour it has, or would be given.
  final HabitHue hue;
  final ValueChanged<GoalDraft> onSave;
  final VoidCallback? onDelete;

  const GoalSheet({
    super.key,
    this.goal,
    required this.habits,
    required this.now,
    required this.hue,
    required this.onSave,
    this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    Goal? goal,
    required List<Habit> habits,
    required DateTime now,
    required HabitHue hue,
    required ValueChanged<GoalDraft> onSave,
    VoidCallback? onDelete,
  }) => _showPlanSheet(
    context,
    (_) => GoalSheet(
      goal: goal,
      habits: habits,
      now: now,
      hue: hue,
      onSave: onSave,
      onDelete: onDelete,
    ),
  );

  @override
  State<GoalSheet> createState() => _GoalSheetState();
}

Future<void> _showPlanSheet(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<void>(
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
      builder: builder,
    );

class _GoalSheetState extends State<GoalSheet> {
  late final _parts = widget.goal == null ? null : goalParts(widget.goal!);
  late final _ctrl = {
    _GoalSlot.verb: TextEditingController(text: _parts?.verb ?? ''),
    _GoalSlot.amount: TextEditingController(
      text: widget.goal == null ? '' : '${widget.goal!.targetValue.round()}',
    ),
    _GoalSlot.unit: TextEditingController(text: _parts?.unit ?? ''),
  };
  final _focus = {for (final s in _GoalSlot.values) s: FocusNode()};
  late final _tap = {
    for (final s in _GoalSlot.values)
      s: TapGestureRecognizer()..onTap = () => _edit(s),
  };
  late final _choices = dueChoices(widget.now);

  _GoalSlot? _editing;
  late DateTime _due =
      widget.goal?.dueDate ??
      _choices.firstWhere(
        (d) => d.difference(widget.now).inDays >= 90,
        orElse: () => _choices.last,
      );
  late String? _habitId = widget.goal?.habitId;
  late bool _byHabit = _habitId != null;
  late int _step = widget.goal?.step ?? 1;
  late HabitHue _hue = widget.hue;
  late int _soFar = widget.goal?.currentValue.round() ?? 0;

  /// Set by hand: picking another habit no longer changes it.
  late bool _stepIsMine = widget.goal != null;

  bool get _isNew => widget.goal == null;
  String _text(_GoalSlot s) => _ctrl[s]!.text.trim();
  int get _target => int.tryParse(_text(_GoalSlot.amount)) ?? 0;

  /// A goal from Trackd may have no unit; it can stay that way.
  bool get _needsUnit => _isNew || _parts!.unit.isNotEmpty;

  _GoalSlot? get _missing => _text(_GoalSlot.verb).isEmpty
      ? _GoalSlot.verb
      : _target < 1
      ? _GoalSlot.amount
      : _needsUnit && _text(_GoalSlot.unit).isEmpty
      ? _GoalSlot.unit
      : null;

  @override
  void initState() {
    super.initState();
    for (final s in _GoalSlot.values) {
      _ctrl[s]!.addListener(_changed);
      _focus[s]!.addListener(() {
        if (!_focus[s]!.hasFocus && _editing == s && mounted) {
          setState(() => _editing = null);
        }
      });
    }
  }

  @override
  void dispose() {
    for (final s in _GoalSlot.values) {
      _ctrl[s]!.dispose();
      _focus[s]!.dispose();
      _tap[s]!.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() {});

  void _edit(_GoalSlot s) {
    final text = _ctrl[s]!;
    text.selection = TextSelection.collapsed(offset: text.text.length);
    setState(() => _editing = s);
    // The field is only there after the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing == s) _focus[s]!.requestFocus();
    });
  }

  void _submitted(_GoalSlot s) {
    final next = _missing;
    if (next != null && next != s) {
      _edit(next);
    } else {
      _focus[s]!.unfocus();
    }
  }

  void _setByHabit(bool on) {
    if (on == _byHabit) return;
    HapticFeedback.selectionClick();
    setState(() {
      _byHabit = on;
      if (!on) {
        if (!_stepIsMine) _step = 1;
      } else if (_habitId == null) {
        _useHabit(widget.habits.first);
      } else {
        _useHabit(widget.habits.firstWhere((h) => h.id == _habitId));
      }
    });
  }

  /// A habit that already says how much ("Read 10 pages") fills in what is
  /// still empty. Its amount is only used when both count the same thing.
  void _useHabit(Habit h) {
    _habitId = h.id;
    final said = amountInHabit(h);
    if (_isNew) {
      if (_text(_GoalSlot.verb).isEmpty) {
        _ctrl[_GoalSlot.verb]!.text = said?.verb ?? shortHabitName(h.name);
      }
      if (_text(_GoalSlot.unit).isEmpty) {
        _ctrl[_GoalSlot.unit]!.text = said == null || said.unit.isEmpty
            ? 'days'
            : said.unit;
      }
    }
    if (_stepIsMine) return;
    final same =
        said != null &&
        said.unit.toLowerCase() == _text(_GoalSlot.unit).toLowerCase();
    _step = same ? said.amount : 1;
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final tomorrow = DateTime(
      widget.now.year,
      widget.now.month,
      widget.now.day + 1,
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: _due.isBefore(tomorrow) ? tomorrow : _due,
      firstDate: tomorrow,
      lastDate: DateTime(widget.now.year + 10, 12, 31),
    );
    if (picked != null && mounted) setState(() => _due = picked);
  }

  void _save() {
    final missing = _missing;
    if (missing != null) {
      _edit(missing);
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).pop();
    widget.onSave(
      GoalDraft(
        verb: upperFirst(_text(_GoalSlot.verb)),
        target: _target,
        unit: _text(_GoalSlot.unit),
        due: _due,
        habitId: _byHabit ? _habitId : null,
        step: _step,
        hue: _hue,
        soFar: _isNew ? null : _soFar,
      ),
    );
  }

  InlineSpan _slot(_GoalSlot s, String hint, TextStyle style) {
    if (_editing == s) {
      return _slotField(
        context,
        key: ValueKey('goal-slot-${s.name}'),
        controller: _ctrl[s]!,
        focus: _focus[s]!,
        hint: hint,
        style: style,
        digits: s == _GoalSlot.amount,
        action: _missing != null && _missing != s
            ? TextInputAction.next
            : TextInputAction.done,
        onDone: () => _submitted(s),
      );
    }
    final text = s == _GoalSlot.amount
        ? (_target > 0 ? grouped(_target) : '')
        : _text(s);
    return _slotWord(
      context.colors,
      text.isEmpty ? hint : text,
      _tap[s]!,
      filled: text.isNotEmpty,
    );
  }

  Widget _sentence() {
    final c = context.colors;
    final style = TextStyle(
      fontSize: AppType.t22,
      height: 1.5,
      letterSpacing: -0.3,
      fontWeight: FontWeight.w600,
      color: c.fg,
    );
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          _slot(_GoalSlot.verb, 'Read', style),
          const TextSpan(text: ' '),
          _slot(_GoalSlot.amount, _byHabit ? '2,000' : '24', style),
          if (_needsUnit || _text(_GoalSlot.unit).isNotEmpty) ...[
            const TextSpan(text: ' '),
            _slot(_GoalSlot.unit, 'books', style),
          ],
          const TextSpan(text: ' by '),
          // Set by the dates below, so it is not a field itself.
          TextSpan(
            text: dueWords(_due, widget.now),
            style: TextStyle(color: c.accent),
          ),
          const TextSpan(text: '.'),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Text(text, style: AppType.label(context.colors.fg)),
  );

  Widget _how() {
    final c = context.colors;
    Widget side(String label, bool byHabit) {
      final on = _byHabit == byHabit;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            onTap: () => _setByHabit(byHabit),
            borderRadius: BorderRadius.circular(8),
            child: AnimatedContainer(
              duration: AppMotion.duration(context, AppMotion.base),
              curve: AppMotion.effects,
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: on
                    ? c.fg.withValues(alpha: 0.12)
                    : c.fg.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.t13_5,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                  color: on ? c.fg : c.muted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.listBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            side('When I do a habit', true),
            const SizedBox(width: 4),
            side('I add it myself', false),
          ],
        ),
      ),
    );
  }

  /// "Each day done adds  − 10 +  pages".
  Widget _counter(
    String label,
    int value,
    String unit,
    ValueChanged<int> onChanged, {
    int min = 1,
  }) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      // At large text the count drops below its label.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: AppType.t15, color: c.fg),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepKey(
                Icons.remove_rounded,
                'Less',
                value > min ? () => onChanged(value - 1) : null,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    grouped(value),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppType.t22,
                      fontWeight: FontWeight.w600,
                      color: c.fg,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              _StepKey(Icons.add_rounded, 'More', () => onChanged(value + 1)),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    unit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.t15, color: c.muted),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _colours() {
    final b = Theme.of(context).brightness;
    return Row(
      children: [
        for (final h in HabitHue.values)
          Semantics(
            button: true,
            selected: h == _hue,
            label: '${upperFirst(h.name)} colour',
            excludeSemantics: true,
            child: InkResponse(
              radius: 24,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _hue = h);
              },
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: AnimatedContainer(
                    duration: AppMotion.duration(context, AppMotion.base),
                    curve: AppMotion.effects,
                    width: 38,
                    height: 38,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: 2,
                        color: h.ink(b).withValues(alpha: h == _hue ? 1 : 0),
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: h.lit(b),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final unit = _text(_GoalSlot.unit);
    final custom = !_choices.any((d) => DateUtils.isSameDay(d, _due));
    void setStep(int v) {
      HapticFeedback.selectionClick();
      setState(() {
        _step = v;
        _stepIsMine = true;
      });
    }

    return _PlanSheetFrame(
      onSave: _save,
      saveLabel: _isNew ? 'Add goal' : 'Save goal',
      ready: _missing == null,
      onDelete: widget.onDelete,
      deleteLabel: 'Delete goal',
      children: [
        const SizedBox(height: 4),
        _sentence(),
        if (widget.habits.isNotEmpty) ...[_label('How it counts'), _how()],
        if (_byHabit) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in widget.habits)
                _PickChip(h.name, h.id == _habitId, () {
                  HapticFeedback.selectionClick();
                  setState(() => _useHabit(h));
                }),
            ],
          ),
        ],
        _counter(
          _byHabit ? 'Each day done adds' : 'Each tap on + adds',
          _step,
          unit,
          setStep,
        ),
        if (!_isNew)
          _counter('So far', _soFar, unit, (v) {
            HapticFeedback.selectionClick();
            setState(() => _soFar = v);
          }, min: 0),
        _label('By'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in _choices)
              _PickChip(dayLabel(d), DateUtils.isSameDay(d, _due), () {
                HapticFeedback.selectionClick();
                setState(() => _due = d);
              }),
            _PickChip(
              custom ? dueWords(_due, widget.now) : 'Pick a date',
              custom,
              _pickDate,
            ),
          ],
        ),
        if (!_byHabit) ...[_label('Color'), _colours()],
        const SizedBox(height: 8),
      ],
    );
  }
}

/// A goal made of steps (Trackd had these): tick them off here.
class GoalStepsSheet extends StatefulWidget {
  final Goal goal;
  final ValueChanged<Milestone> onTick;
  final VoidCallback onDelete;

  const GoalStepsSheet({
    super.key,
    required this.goal,
    required this.onTick,
    required this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    required Goal goal,
    required ValueChanged<Milestone> onTick,
    required VoidCallback onDelete,
  }) => _showPlanSheet(
    context,
    (_) => GoalStepsSheet(goal: goal, onTick: onTick, onDelete: onDelete),
  );

  @override
  State<GoalStepsSheet> createState() => _GoalStepsSheetState();
}

class _GoalStepsSheetState extends State<GoalStepsSheet> {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final steps = [...widget.goal.milestones]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return _PlanSheetFrame(
      onSave: () => Navigator.of(context).pop(),
      saveLabel: 'Done',
      ready: true,
      onDelete: widget.onDelete,
      deleteLabel: 'Delete goal',
      children: [
        const SizedBox(height: 4),
        Text(
          widget.goal.title,
          style: TextStyle(
            fontSize: AppType.t22,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            color: c.fg,
          ),
        ),
        const SizedBox(height: 12),
        for (final m in steps)
          CheckboxListTile(
            value: m.isDone,
            onChanged: (_) {
              HapticFeedback.selectionClick();
              setState(() => widget.onTick(m));
            },
            title: Text(
              m.title,
              style: TextStyle(
                fontSize: AppType.t15,
                color: m.isDone ? c.muted : c.fg,
              ),
            ),
            activeColor: c.accent,
            checkColor: c.onAccent,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// A plan sheet's grip, scrolling body, and the row under it: close, delete
/// when there is something to delete, and the tick.
class _PlanSheetFrame extends StatelessWidget {
  final List<Widget> children;
  final VoidCallback onSave;
  final String saveLabel;
  final bool ready;
  final VoidCallback? onDelete;
  final String deleteLabel;

  const _PlanSheetFrame({
    required this.children,
    required this.onSave,
    required this.saveLabel,
    required this.ready,
    required this.onDelete,
    required this.deleteLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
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
                    child: onDelete == null
                        ? const SizedBox(height: 44)
                        : Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: TextButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  onDelete!();
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: c.destructive,
                                  minimumSize: const Size(88, 44),
                                ),
                                child: Text(deleteLabel),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  _RoundKey(
                    icon: Icons.check_rounded,
                    tooltip: saveLabel,
                    primary: true,
                    lit: ready,
                    onPressed: onSave,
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
