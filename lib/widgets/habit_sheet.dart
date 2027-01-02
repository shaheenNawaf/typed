part of 'voice_memo_sheet.dart';

/// What the habit sheet hands back.
class HabitDraft {
  final String name;
  final String cue;

  /// "HH:mm", null for any time.
  final String? time;
  final bool remind;

  /// Switched on for a habit that runs on its own.
  final bool remindAnyway;

  /// Stays on the lock screen until done.
  final bool keepReminder;
  final HabitFrequency frequency;
  final List<int> customDays;
  final int timesPerWeek;
  final int target;
  final String unit;

  const HabitDraft({
    required this.name,
    this.cue = '',
    this.time,
    this.remind = false,
    this.remindAnyway = false,
    this.keepReminder = false,
    this.frequency = HabitFrequency.daily,
    this.customDays = const [],
    this.timesPerWeek = 3,
    this.target = 1,
    this.unit = '',
  });
}

enum _Slot { name, cue, unit }

/// A habit is a sentence: "After dinner, I will read 10 pages at 9:30 PM,
/// every day." The accent words are the fields; tapping one edits it where
/// it stands. Chips set the days, one stepper sets how many.
class HabitSheet extends StatefulWidget {
  /// The habit being changed; null for a new one.
  final Habit? habit;

  /// What was already typed for a new one.
  final String initialName;
  final ValueChanged<HabitDraft> onSave;

  /// New habits only: it was a task or a note after all. Gets the name.
  final void Function(CaptureKind kind, String text)? onOtherKind;

  /// Changing only.
  final VoidCallback? onDelete;

  const HabitSheet({
    super.key,
    this.habit,
    this.initialName = '',
    required this.onSave,
    this.onOtherKind,
    this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    Habit? habit,
    String initialName = '',
    required ValueChanged<HabitDraft> onSave,
    void Function(CaptureKind kind, String text)? onOtherKind,
    VoidCallback? onDelete,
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
    builder: (_) => HabitSheet(
      habit: habit,
      initialName: initialName,
      onSave: onSave,
      onOtherKind: onOtherKind,
      onDelete: onDelete,
    ),
  );

  @override
  State<HabitSheet> createState() => _HabitSheetState();
}

class _HabitSheetState extends State<HabitSheet> {
  late final _ctrl = {
    _Slot.name: TextEditingController(
      text: lowerFirst(widget.habit?.name ?? widget.initialName.trim()),
    ),
    _Slot.cue: TextEditingController(text: widget.habit?.cue ?? ''),
    _Slot.unit: TextEditingController(text: widget.habit?.unit ?? ''),
  };
  final _focus = {for (final s in _Slot.values) s: FocusNode()};
  late final _tap = {
    for (final s in _Slot.values)
      s: TapGestureRecognizer()..onTap = () => _edit(s),
  };
  late final _timeTap = TapGestureRecognizer()..onTap = _pickTime;

  _Slot? _editing;
  late String? _time = widget.habit?.remindTimes.firstOrNull;
  late bool _remind = widget.habit?.remind ?? false;
  late bool _remindAnyway = widget.habit?.remindAnyway ?? false;
  late bool _keep = widget.habit?.keepReminder ?? false;
  late final bool _automatic =
      widget.habit?.remindersFaded(todayEpochDay()) ?? false;
  bool get _resting => _remind && _automatic && !_remindAnyway;
  late var _frequency = widget.habit?.frequency ?? HabitFrequency.daily;
  late final _days = {...?widget.habit?.customDays};
  late var _times = widget.habit?.timesPerWeek ?? 3;
  late var _target = widget.habit?.goal ?? 1;

  bool get _isNew => widget.habit == null;
  bool get _weekly => _frequency == HabitFrequency.xPerWeek;
  String _text(_Slot s) => _ctrl[s]!.text.trim();

  @override
  void initState() {
    super.initState();
    for (final s in _Slot.values) {
      _ctrl[s]!.addListener(_changed);
      _focus[s]!.addListener(() {
        if (!_focus[s]!.hasFocus && _editing == s && mounted) {
          setState(() => _editing = null);
        }
      });
    }
    if (_isNew && _text(_Slot.name).isEmpty) {
      _editing = _Slot.name;
      _focusNext(_Slot.name);
    }
  }

  @override
  void dispose() {
    for (final s in _Slot.values) {
      _ctrl[s]!.dispose();
      _focus[s]!.dispose();
      _tap[s]!.dispose();
    }
    _timeTap.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  void _edit(_Slot s) {
    final text = _ctrl[s]!;
    text.selection = TextSelection.collapsed(offset: text.text.length);
    setState(() => _editing = s);
    _focusNext(s);
  }

  // The field is only there after the next frame.
  void _focusNext(_Slot s) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _editing == s) _focus[s]!.requestFocus();
  });

  void _submitted(_Slot s) {
    if (s == _Slot.name && _text(_Slot.cue).isEmpty && _isNew) {
      _edit(_Slot.cue);
    } else {
      _focus[s]!.unfocus();
    }
  }

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final p = _time?.split(':').map(int.tryParse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: p != null && p.length == 2 && p[0] != null && p[1] != null
          ? TimeOfDay(hour: p[0]!, minute: p[1]!)
          : TimeOfDay.now(),
    );
    if (picked == null || !mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(() {
      // A time picked for the first time is one to be reminded at.
      if (_time == null) _remind = HabitWidget.canRemind;
      _time = '${two(picked.hour)}:${two(picked.minute)}';
    });
  }

  void _setRemind(bool on) {
    HapticFeedback.selectionClick();
    if (on && _time == null) {
      _pickTime();
      return;
    }
    setState(() {
      _remind = on;
      _remindAnyway = on && _automatic;
    });
  }

  Widget _reminder(BuildContext context) {
    final on = _remind && !_resting;
    return Column(
      children: [
        _switchRow(
          context,
          icon: _resting
              ? Icons.notifications_paused_outlined
              : Icons.notifications_none_rounded,
          label: _resting ? 'You do this on your own now' : 'Remind me',
          value: on,
          onChanged: _setRemind,
        ),
        EaseSize(
          duration: AppMotion.fast,
          alignment: Alignment.topCenter,
          child: on
              ? _switchRow(
                  context,
                  icon: Icons.push_pin_outlined,
                  label: 'Keep until done',
                  value: _keep,
                  onChanged: (keep) {
                    HapticFeedback.selectionClick();
                    setState(() => _keep = keep);
                  },
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _switchRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final c = context.colors;
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(icon, size: 22, color: value ? c.accent : c.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: AppType.t15,
                    fontWeight: FontWeight.w500,
                    color: c.fg,
                  ),
                ),
              ),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }

  void _setFrequency(HabitFrequency f) {
    HapticFeedback.selectionClick();
    setState(() {
      _frequency = f;
      if (f == HabitFrequency.pickDays && _days.isEmpty) {
        _days.add(DateTime.now().weekday % 7);
      }
    });
  }

  void _toggleDay(int day) {
    // One day always stays: a habit on no days is never due.
    if (_days.length == 1 && _days.contains(day)) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (!_days.remove(day)) _days.add(day);
    });
  }

  void _step(int by) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_weekly) {
        _times = (_times + by).clamp(1, 7);
      } else {
        _target = (_target + by).clamp(1, 999);
      }
    });
  }

  void _save() {
    final name = _text(_Slot.name);
    if (name.isEmpty) {
      _edit(_Slot.name);
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).pop();
    widget.onSave(
      HabitDraft(
        name: upperFirst(name),
        cue: _text(_Slot.cue),
        time: _time,
        remind: _remind && _time != null,
        remindAnyway: _remindAnyway,
        keepReminder: _keep,
        frequency: _frequency,
        customDays: _days.toList()..sort(),
        timesPerWeek: _times,
        target: _target,
        unit: _target > 1 ? _text(_Slot.unit) : '',
      ),
    );
  }

  String get _daysWords => frequencyWords(
    _frequency,
    customDays: _days.toList(),
    timesPerWeek: _times,
  );

  /// An accent word of the sentence, or the field it turns into.
  InlineSpan _slot(
    BuildContext context,
    _Slot s,
    String hint,
    TextStyle style,
  ) {
    if (_editing == s) {
      return _slotField(
        context,
        key: ValueKey('habit-slot-${s.name}'),
        controller: _ctrl[s]!,
        focus: _focus[s]!,
        hint: hint,
        style: style,
        action: s == _Slot.name && _isNew
            ? TextInputAction.next
            : TextInputAction.done,
        onDone: () => _submitted(s),
      );
    }
    final text = _text(s);
    return _slotWord(
      context.colors,
      text.isEmpty ? hint : text,
      _tap[s]!,
      filled: text != '',
    );
  }

  Widget _sentence(BuildContext context) {
    final c = context.colors;
    final style = TextStyle(
      fontSize: AppType.t22,
      height: 1.5,
      letterSpacing: -0.3,
      fontWeight: FontWeight.w600,
      color: c.fg,
    );
    final time = _time == null ? null : clockWords(_time!);
    final cue = _text(_Slot.cue);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          // While it is being typed the lead holds still; "before bed" drops
          // it once the word is in.
          if (_editing == _Slot.cue || cueLead(cue).isNotEmpty)
            const TextSpan(text: 'After '),
          if (_editing != _Slot.cue && cueLead(cue).isEmpty)
            _slotWord(c, upperFirst(cue), _tap[_Slot.cue]!, filled: true)
          else
            _slot(context, _Slot.cue, 'dinner', style),
          const TextSpan(text: ', I will '),
          _slot(context, _Slot.name, 'read 10 pages', style),
          const TextSpan(text: ' at '),
          _slotWord(c, time ?? 'any time', _timeTap, filled: time != null),
          if (time != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Semantics(
                button: true,
                label: 'Any time',
                child: InkResponse(
                  radius: 18,
                  onTap: () => setState(() {
                    _time = null;
                    _remind = false;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 2, 4),
                    child: Icon(Icons.close_rounded, size: 18, color: c.muted),
                  ),
                ),
              ),
            ),
          const TextSpan(text: ', '),
          // Set by the chips below, so it is not a field itself.
          TextSpan(
            text: _daysWords,
            style: TextStyle(color: c.accent),
          ),
          const TextSpan(text: '.'),
        ],
      ),
    );
  }

  Widget _dayPicker() {
    final c = context.colors;
    return Row(
      children: [
        for (final weekday in WeekStart.orderedDays())
          Expanded(
            child: Semantics(
              button: true,
              selected: _days.contains(weekday % 7),
              label: weekdayName(weekday),
              excludeSemantics: true,
              child: InkResponse(
                radius: 24,
                onTap: () => _toggleDay(weekday % 7),
                child: SizedBox(
                  height: 44,
                  child: Center(
                    child: AnimatedContainer(
                      duration: AppMotion.duration(context, AppMotion.base),
                      curve: AppMotion.effects,
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _days.contains(weekday % 7)
                            ? c.accent
                            : c.accent.withValues(alpha: 0),
                        border: Border.all(
                          color: _days.contains(weekday % 7)
                              ? c.accent
                              : c.border,
                        ),
                      ),
                      child: Text(
                        weekdayName(weekday)[0],
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: AppType.t13_5,
                          fontWeight: FontWeight.w600,
                          color: _days.contains(weekday % 7)
                              ? c.onAccent
                              : c.fg,
                        ),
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

  /// "− Once a day +", "− 8 glasses a day +", "− 3 times a week +".
  Widget _stepper(BuildContext context) {
    final c = context.colors;
    final style = TextStyle(
      fontSize: AppType.t15,
      fontWeight: FontWeight.w500,
      color: c.fg,
    );
    final n = _weekly ? _times : _target;
    return Row(
      children: [
        _StepKey(Icons.remove_rounded, 'Fewer', n > 1 ? () => _step(-1) : null),
        const SizedBox(width: 12),
        Flexible(
          child: Text.rich(
            _weekly || n == 1
                ? TextSpan(
                    text:
                        '${upperFirst(timesWords(n))} a ${_weekly ? 'week' : 'day'}',
                  )
                : TextSpan(
                    children: [
                      TextSpan(text: '$n '),
                      _slot(context, _Slot.unit, 'times', style),
                      const TextSpan(text: ' a day'),
                    ],
                  ),
            style: style,
          ),
        ),
        const SizedBox(width: 12),
        _StepKey(
          Icons.add_rounded,
          'More',
          _weekly && n == 7 ? null : () => _step(1),
        ),
      ],
    );
  }

  String get _summary {
    if (_text(_Slot.name).isEmpty) return 'New habit';
    final time = _time == null ? null : clockWords(_time!);
    final when = '$_daysWords${time == null ? '' : ' at $time'}';
    return _isNew ? 'Got it: 1 habit, $when' : upperFirst(when);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final named = _text(_Slot.name).isNotEmpty;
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
                    children: [
                      Text(
                        _summary,
                        style: TextStyle(
                          fontSize: AppType.t13_5,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _sentence(context),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (f, label) in [
                            (HabitFrequency.daily, 'Every day'),
                            (HabitFrequency.weekdays, 'Weekdays'),
                            (HabitFrequency.weekends, 'Weekends'),
                            (HabitFrequency.pickDays, 'Pick days'),
                            (
                              HabitFrequency.xPerWeek,
                              '${upperFirst(timesWords(_times))} a week',
                            ),
                          ])
                            _PickChip(
                              label,
                              _frequency == f,
                              () => _setFrequency(f),
                            ),
                        ],
                      ),
                      EaseSize(
                        duration: AppMotion.fast,
                        alignment: Alignment.topCenter,
                        child: _frequency == HabitFrequency.pickDays
                            ? Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: _dayPicker(),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      const SizedBox(height: 20),
                      _stepper(context),
                      if (HabitWidget.canRemind) ...[
                        const SizedBox(height: 12),
                        _reminder(context),
                      ],
                      const SizedBox(height: 8),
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
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: widget.onDelete != null
                            ? TextButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  widget.onDelete!();
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: c.destructive,
                                  minimumSize: const Size(88, 44),
                                ),
                                child: const Text('Delete habit'),
                              )
                            : widget.onOtherKind == null
                            ? const SizedBox(height: 44)
                            : TextFieldTapRegion(
                                child: QuietChoice(
                                  value: 'habit',
                                  options: const {
                                    'task': 'Task',
                                    'habit': 'Habit',
                                    'note': 'Note',
                                  },
                                  onChanged: (v) {
                                    if (v == 'habit') return;
                                    Navigator.of(context).pop();
                                    widget.onOtherKind!(
                                      CaptureKind.values.byName(v),
                                      upperFirst(_text(_Slot.name)),
                                    );
                                  },
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _RoundKey(
                    icon: Icons.check_rounded,
                    tooltip: _isNew ? 'Add habit' : 'Save habit',
                    primary: true,
                    lit: named,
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

/// A word of a plan sentence while it is being typed, where it stands.
InlineSpan _slotField(
  BuildContext context, {
  required Key key,
  required TextEditingController controller,
  required FocusNode focus,
  required String hint,
  required TextStyle style,
  required TextInputAction action,
  required VoidCallback onDone,
  bool digits = false,
}) {
  final c = context.colors;
  final line = UnderlineInputBorder(
    borderSide: BorderSide(color: c.accent, width: 2),
  );
  return WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: math.min(MediaQuery.sizeOf(context).width, 640) - 48,
      ),
      child: IntrinsicWidth(
        child: TextField(
          key: key,
          controller: controller,
          focusNode: focus,
          textInputAction: action,
          keyboardType: digits ? TextInputType.number : null,
          inputFormatters: digits
              ? [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(7),
                ]
              : null,
          onEditingComplete: onDone,
          onTapOutside: (_) => focus.unfocus(),
          cursorColor: c.accent,
          style: style.copyWith(color: c.accent),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.zero,
            hintText: hint,
            hintStyle: style.copyWith(color: c.muted),
            border: line,
            enabledBorder: line,
            focusedBorder: line,
          ),
        ),
      ),
    ),
  );
}

/// The same word at rest: accent and underlined, muted while still a hint.
TextSpan _slotWord(
  AppColors c,
  String text,
  GestureRecognizer tap, {
  required bool filled,
}) => TextSpan(
  text: text,
  recognizer: tap,
  style: TextStyle(
    color: filled ? c.accent : c.muted,
    decoration: TextDecoration.underline,
    decorationColor: (filled ? c.accent : c.muted).withValues(alpha: 0.45),
    decorationThickness: 1.5,
  ),
);

/// One of a few choices, filled when it is the one.
class _PickChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;

  const _PickChip(this.label, this.on, this.onTap);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? c.accent : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: on ? c.accent : c.border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppType.t13_5,
                fontWeight: FontWeight.w500,
                color: on ? c.onAccent : c.fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// − or + of a stepper.
class _StepKey extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _StepKey(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton.outlined(
      tooltip: label,
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        foregroundColor: c.fg,
        disabledForegroundColor: c.muted.withValues(alpha: 0.5),
        side: BorderSide(color: c.border),
      ),
    );
  }
}
