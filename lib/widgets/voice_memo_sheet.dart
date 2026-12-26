import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import '../utils/category_icon.dart';
import '../utils/note_kind.dart' show kTransfer, nextMoneyType;
import '../utils/task_dates.dart' show taskWhenMeta;
import '../utils/task_icon.dart';
import '../voice/spend_parser.dart';
import '../voice/transcriber.dart';
import '../voice/typed_capture.dart';
import '../voice/voice_feedback.dart';
import '../voice/voice_highlight.dart';
import '../voice/voice_shaper.dart';
import '../voice/when_parser.dart';
import 'ease_size.dart';
import 'entry_sheet.dart' show kDefaultCategories;
import 'home_modules.dart';
import 'mobile_nav.dart';
import 'quiet_choice.dart';
import 'task_row.dart';

part 'capture_example.dart';
part 'type_sheet.dart';

/// An existing to-do list a voice memo's tasks can be added to.
class VoiceListTarget {
  final String id;
  final String title;
  const VoiceListTarget(this.id, this.title);
}

/// What the user chose to save from a voice memo.
class VoiceMemoResult {
  final VoiceKind kind;
  final String title;
  final String content;

  /// Add the tasks to this existing list instead of creating one.
  final String? appendToId;

  /// The task lines on their own (for appending).
  final List<String> tasks;

  /// Tasks with the reminder each one asked for.
  final List<VoiceTaskOut> taskItems;

  /// Expenses (and income) to log: an expense memo's, or a list's money.
  final List<VoiceSpend> spends;

  const VoiceMemoResult({
    required this.kind,
    required this.title,
    required this.content,
    this.appendToId,
    this.tasks = const [],
    this.taskItems = const [],
    this.spends = const [],
  });
}

/// A saved task line and when to remind about it (null: no reminder).
class VoiceTaskOut {
  final String line;
  final DateTime? remindAt;
  const VoiceTaskOut(this.line, this.remindAt);
}

/// Dictating into an open note or list: the shape is fixed to match it and
/// Save adds to it.
class VoiceAppendTarget {
  final String title;
  final bool isList;
  const VoiceAppendTarget(this.title, {required this.isList});
}

class _TaskEdit {
  final TextEditingController ctrl;
  SpokenWhen? when;
  bool remind;

  _TaskEdit(String text, [this.when])
    : ctrl = TextEditingController(text: text),
      remind = when != null;

  factory _TaskEdit.from(VoiceTask t) => _TaskEdit(t.text, t.when);

  String get line {
    final text = ctrl.text.trim();
    return when == null ? text : '$text — ${when!.label}';
  }
}

class _SpendEdit {
  final TextEditingController amount;
  final TextEditingController note;
  String category;
  String type;

  _SpendEdit(VoiceSpend s)
    : amount = TextEditingController(text: s.amount),
      note = TextEditingController(text: s.note),
      category = s.category,
      type = s.type;

  /// The category it had as an expense, for switching back.
  String? _asExpense;

  void switchType() {
    if (type == 'expense') _asExpense = category;
    type = nextMoneyType(type);
    category = type == 'expense' && _asExpense != null
        ? _asExpense!
        : categoryForType(note.text, type);
  }

  void dispose() {
    amount.dispose();
    note.dispose();
  }
}

/// Record → live transcript → review as a note or a to-do list.
///
/// The transcript is written to prefs as it arrives, so a dismissed sheet,
/// a crash or a lost permission never loses a memo: the next time the sheet
/// opens it picks the draft back up. Only Save or Discard clears it.
class VoiceMemoSheet extends StatefulWidget {
  /// Existing lists a to-do memo can be added to, most recent first.
  final List<VoiceListTarget> lists;

  /// Dictating into this open note or list instead of making a new one.
  final VoiceAppendTarget? appendTo;

  /// Shown before expense amounts ("₱").
  final String currencySymbol;

  /// Offered when the phone can't listen; null while dictating into a note.
  final VoidCallback? onTypeInstead;

  const VoiceMemoSheet({
    super.key,
    this.lists = const [],
    this.appendTo,
    this.currencySymbol = '',
    this.onTypeInstead,
  });

  static const draftKey = 'voice_draft_v1';

  static Future<VoiceMemoResult?> show(
    BuildContext context, {
    List<VoiceListTarget> lists = const [],
    VoiceAppendTarget? appendTo,
    String currencySymbol = '',
    VoidCallback? onTypeInstead,
  }) {
    final c = context.colors;
    // Opened from the dock's + (tap menu or hold): grow out of that corner
    // and shrink back into it (docs/VISUAL-IDENTITY.md, "Voice sheet").
    final fromCreate = appendTo == null && MobileNav.createKeyRect() != null;
    return showModalBottomSheet<VoiceMemoResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.surface,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.panel),
        ),
      ),
      builder: (context) {
        final sheet = VoiceMemoSheet(
          lists: lists,
          appendTo: appendTo,
          currencySymbol: currencySymbol,
          onTypeInstead: onTypeInstead,
        );
        final route = ModalRoute.of(context)?.animation;
        if (!fromCreate ||
            route == null ||
            MediaQuery.disableAnimationsOf(context)) {
          return sheet;
        }
        return _GrowFromCreate(animation: route, child: sheet);
      },
    );
  }

  @override
  State<VoiceMemoSheet> createState() => _VoiceMemoSheetState();
}

enum _Phase { preparing, listening, problem, review }

class _VoiceMemoSheetState extends State<VoiceMemoSheet>
    with TickerProviderStateMixin {
  /// New words fade up out of a blur (docs/VISUAL-IDENTITY.md, "Voice
  /// sheet"): everything from [_settled] on is still arriving.
  // Made in initState, not lazily: a sheet closed before any words
  // arrived would first create it inside dispose().
  late final AnimationController _wordsIn;
  int _settled = 0;

  late final Transcriber _transcriber = VoiceMemo.createTranscriber();

  _Phase _phase = _Phase.preparing;
  TranscriberProblem? _problem;
  bool _recovered = false;

  /// Transcript from earlier takes ("Keep talking" appends to it).
  String _before = '';
  String _live = '';

  /// Seconds recorded this take, counted by [_ticker].
  int _seconds = 0;
  Timer? _ticker;

  // Review state.
  VoiceKind _kind = VoiceKind.note;
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _tasks = <_TaskEdit>[];
  final _spends = <_SpendEdit>[];
  List<String> _other = const [];
  VoiceDraft? _draft;
  bool _titleEdited = false;
  bool _bodyEdited = false;

  /// The optional on-device model is reshaping the draft.
  bool _refining = false;
  bool _refined = false;

  /// Any edit in review: a late model draft must never overwrite it.
  bool _touched = false;

  /// Dictating into a note: keep every sentence as text instead of
  /// turning the task-like ones into checkboxes.
  bool _asWritten = false;
  int _refineRun = 0;

  /// For the voice log: how long the model took, and the recogniser's text
  /// from before the user corrected it (null: never corrected).
  int? _refineMs;
  String? _heardBeforeFix;

  /// Recent input loudness (0..1), newest last, for the level meter.
  final _levels = <double>[];
  bool _heardSound = false;

  /// "Keep talking" after editing: the new take is shaped on its own and
  /// added to the edited draft instead of replacing it.
  int? _mergeFrom;

  /// Review: the raw transcript, editable, behind a toggle.
  bool _showTranscript = false;
  final _transcriptCtrl = TextEditingController();

  /// Review: which list a to-do memo goes to (null = a new list).
  String? _appendToId;

  String get _transcript =>
      [_before, _live].where((s) => s.trim().isNotEmpty).join(' ').trim();

  /// The rules draft of what has been said so far, for the cards that
  /// appear while listening; re-shaped only when the words change.
  String _shapedFor = '';
  VoiceDraft? _shaped;
  VoiceDraft? get _heardSoFar {
    final t = _transcript;
    if (t != _shapedFor) {
      _shapedFor = t;
      _shaped = t.isEmpty ? null : shapeVoiceMemo(t, talking: true);
    }
    return _shaped;
  }

  @override
  void initState() {
    super.initState();
    _wordsIn = AnimationController(
      vsync: this,
      value: 1,
      duration: const Duration(milliseconds: 260),
    );
    _begin();
  }

  Future<void> _begin() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(VoiceMemoSheet.draftKey)?.trim() ?? '';
    if (!mounted) return;
    if (saved.isNotEmpty) {
      // A memo from last time was never saved or discarded: offer it first.
      _before = saved;
      _recovered = true;
      _toReview();
      return;
    }
    await _listen();
  }

  Future<void> _listen() async {
    setState(() {
      _phase = _Phase.preparing;
      _problem = null;
    });
    final problem = await _transcriber.prepare();
    if (!mounted) return;
    if (problem != null) {
      setState(() {
        _phase = _Phase.problem;
        _problem = problem;
      });
      return;
    }
    HapticFeedback.lightImpact();
    _live = '';
    _levels.clear();
    _heardSound = false;
    _seconds = 0;
    _ticker?.cancel();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => mounted ? setState(() => _seconds++) : null,
    );
    setState(() => _phase = _Phase.listening);
    await _transcriber.start(
      onText: (text) {
        if (!mounted) return;
        // Never let a blank update erase words already on screen.
        if (text.trim().isEmpty && _live.trim().isNotEmpty) return;
        final was = _transcript;
        setState(() => _live = text);
        _markArriving(was, _transcript);
        _saveDraft();
      },
      onLevel: (level) {
        if (!mounted) return;
        setState(() {
          _levels.add(level);
          if (_levels.length > 40) _levels.removeAt(0);
          if (level > 0.15) _heardSound = true;
        });
      },
      onProblem: (problem) {
        if (!mounted) return;
        _stopClock();
        // Keep whatever was heard; the review explains what happened.
        _before = _transcript;
        _live = '';
        _saveDraft();
        if (_before.isNotEmpty) {
          _toReview();
        } else {
          setState(() {
            _phase = _Phase.problem;
            _problem = problem;
          });
        }
      },
    );
  }

  void _stopClock() {
    _ticker?.cancel();
  }

  Future<void> _done() async {
    _stopClock();
    HapticFeedback.lightImpact();
    final shown = _live;
    final stopped = await _transcriber.stop();
    if (!mounted) return;
    // What the user watched appear is the floor: a recogniser that hands
    // back less (or nothing) on stop must not empty the memo.
    final text = stopped.trim().length >= shown.trim().length ? stopped : shown;
    _before = [_before, text].where((s) => s.trim().isNotEmpty).join(' ');
    _live = '';
    _saveDraft();
    _toReview();
  }

  /// Cancel keeps nothing from this take; earlier takes stay in review.
  Future<void> _cancelTake() async {
    _stopClock();
    await _transcriber.cancel();
    if (!mounted) return;
    _live = '';
    if (_before.isEmpty) {
      await _clearDraft();
      if (mounted) Navigator.of(context).pop();
    } else {
      await _saveDraft();
      _toReview();
    }
  }

  void _toReview() {
    final mergeFrom = _mergeFrom;
    _mergeFrom = null;
    if (mergeFrom != null) {
      // The user had edited the draft: keep their edits and add what the
      // new take said on its own.
      final added = _transcript.length > mergeFrom
          ? _transcript.substring(mergeFrom).trim()
          : '';
      if (added.isNotEmpty) _mergeTake(shapeVoiceMemo(added), added);
      _transcriptCtrl.text = _transcript;
      setState(() => _phase = _Phase.review);
      return;
    }
    _applyDraft(shapeVoiceMemo(_transcript));
    _transcriptCtrl.text = _transcript;
    _touched = false;
    _refined = false;
    setState(() => _phase = _Phase.review);
    _refine();
  }

  void _mergeTake(VoiceDraft take, String said) {
    _tasks.addAll(take.tasks.map(_TaskEdit.from));
    _spends.addAll(take.spends.map(_SpendEdit.new));
    _other = [..._other, ...take.other];
    final extra = _asWritten ? voiceAsWritten(said) : take.noteBody.trim();
    if (extra.isNotEmpty) {
      _body.text = [
        _body.text.trim(),
        extra,
      ].where((s) => s.isNotEmpty).join('\n\n');
    }
  }

  /// Re-shape from the (possibly corrected) transcript. Replaces the
  /// draft, so it is an explicit action.
  void _reshape() {
    final text = _transcriptCtrl.text.trim();
    if (text != _transcript) _heardBeforeFix ??= _transcript;
    _before = text;
    _live = '';
    _saveDraft();
    _showTranscript = false;
    _toReview();
  }

  /// Rules draft first (instant), then the model's, if it is installed and
  /// the user has not started editing.
  Future<void> _refine() async {
    final run = ++_refineRun;
    final transcript = _transcript;
    if (transcript.isEmpty) return;
    setState(() => _refining = true);
    VoiceDraft? better;
    final clock = Stopwatch()..start();
    try {
      better = await VoiceMemo.refine(transcript);
    } catch (_) {
      better = null;
    }
    if (!mounted || run != _refineRun) return;
    if (better != null) _refineMs = clock.elapsedMilliseconds;
    setState(() {
      _refining = false;
      if (better != null && !_touched) {
        _applyDraft(better);
        _refined = true;
      }
    });
  }

  void _applyDraft(VoiceDraft draft) {
    for (final t in _tasks) {
      t.ctrl.dispose();
    }
    for (final s in _spends) {
      s.dispose();
    }
    _tasks
      ..clear()
      ..addAll(draft.tasks.map(_TaskEdit.from));
    _spends
      ..clear()
      ..addAll(draft.spends.map(_SpendEdit.new));
    _other = List.of(draft.other);
    _draft = draft;
    // Dictating into an open note or list: its shape is fixed.
    final into = widget.appendTo;
    _kind = into == null
        ? draft.kind
        : into.isList
        ? VoiceKind.todo
        : VoiceKind.note;
    _title.text = draft.title;
    _body.text = _asWritten ? voiceAsWritten(_transcript) : draft.noteBody;
    _titleEdited = false;
    _bodyEdited = false;
  }

  Future<void> _saveDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(VoiceMemoSheet.draftKey, _transcript);
  }

  Future<void> _clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(VoiceMemoSheet.draftKey);
  }

  void _setKind(String value) {
    final kind = switch (value) {
      'todo' => VoiceKind.todo,
      'expense' => VoiceKind.expense,
      _ => VoiceKind.note,
    };
    if (kind == _kind) return;
    _touched = true;
    setState(() {
      _kind = kind;
      final draft = _draft;
      if (!_titleEdited && draft != null) {
        _title.text = kind == VoiceKind.todo
            ? draft.listTitle
            : draft.noteTitle;
      }
      // An untouched note body follows the edited task list.
      if (kind == VoiceKind.note && !_bodyEdited) {
        _body.text = _noteBodyFromReview();
      }
    });
  }

  void _setWritten(String value) {
    final asWritten = value == 'text';
    if (asWritten == _asWritten) return;
    _touched = true;
    setState(() {
      _asWritten = asWritten;
      if (!_bodyEdited) {
        _body.text = asWritten
            ? voiceAsWritten(_transcript)
            : _noteBodyFromReview();
      }
    });
  }

  /// Dictating into a note and some of it sounded like tasks: offer to
  /// keep it as written.
  bool get _offerAsWritten {
    final into = widget.appendTo;
    return into != null && !into.isList && (_tasks.isNotEmpty || _asWritten);
  }

  /// A list that also logs money: the memo had both ("call Ate Joy at 4,
  /// then 180 for Grab"). Not when dictating into an open list.
  bool get _mixed => _spends.isNotEmpty && widget.appendTo == null;

  /// Money saved with this memo: all of it as an expense, and alongside
  /// the tasks of a mixed list.
  List<VoiceSpend> get _moneyOut =>
      _kind == VoiceKind.expense || (_kind == VoiceKind.todo && _mixed)
      ? _spendsOut
      : const [];

  Widget _sectionLabel(BuildContext context, String text) => Padding(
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

  /// Whether Save has anything to save for the chosen kind.
  bool get _hasSomethingToAdd => switch (_kind) {
    VoiceKind.todo => _liveTasks.isNotEmpty || _moneyOut.isNotEmpty,
    VoiceKind.expense => _spendsOut.isNotEmpty,
    _ => _title.text.trim().isNotEmpty || _body.text.trim().isNotEmpty,
  };

  List<_TaskEdit> get _liveTasks =>
      _tasks.where((t) => t.ctrl.text.trim().isNotEmpty).toList();

  List<String> get _taskTexts => [for (final t in _liveTasks) t.line];

  String _noteBodyFromReview() => VoiceDraft(
    noteTitle: '',
    listTitle: '',
    kind: VoiceKind.note,
    tasks: [for (final t in _liveTasks) VoiceTask(t.ctrl.text.trim(), t.when)],
    other: _other,
  ).noteBody;

  List<VoiceSpend> get _spendsOut => [
    for (final e in _spends)
      if (double.tryParse(e.amount.text.replaceAll(',', '').trim())
          case final v? when v > 0)
        VoiceSpend(
          amount: e.amount.text.replaceAll(',', '').trim(),
          note: e.note.text.trim(),
          category: e.category,
          type: e.type,
        ),
  ];

  /// Save: the result cards drop away first, then the sheet closes (and,
  /// opened from +, shrinks back into it).
  bool _dropping = false;

  Future<void> _save() async {
    if (_dropping) return;
    final cards = _kind == VoiceKind.expense
        ? _spends.length
        : _kind == VoiceKind.todo
        ? _tasks.length + (_mixed ? _spends.length : 0)
        : 0;
    if (cards > 0 && !MediaQuery.disableAnimationsOf(context)) {
      setState(() => _dropping = true);
      HapticFeedback.lightImpact();
      await Future.delayed(
        Duration(milliseconds: 200 + 30 * cards.clamp(0, 6)),
      );
      if (!mounted) return;
    }
    _finishSave();
  }

  void _finishSave() {
    final title = _title.text.trim();
    final todo = _kind == VoiceKind.todo;
    final content = todo
        ? _taskTexts.map((t) => '- [ ] $t\n').join()
        : _body.text.trim();
    final draft = _draft;
    unawaited(
      VoiceFeedback.record(
        VoiceFeedback.entry(
          at: DateTime.now(),
          heard: _heardBeforeFix ?? _transcript,
          transcript: _transcript,
          draft: draft,
          usedModel: _refined,
          modelMs: _refineMs,
          // Changed by hand, or saved as something the draft did not say.
          edited:
              _touched ||
              _heardBeforeFix != null ||
              (draft != null && (draft.kind != _kind || draft.title != title)),
          locale: SystemTranscriber.lastLocale,
          savedKind: _kind.name,
          savedTitle: title,
          savedContent: [
            if (_kind != VoiceKind.expense) content,
            for (final s in _moneyOut) '${s.amount} ${s.category} ${s.note}',
          ].where((s) => s.isNotEmpty).join('\n'),
        ),
      ),
    );
    _clearDraft();
    final now = DateTime.now();
    Navigator.of(context).pop(
      VoiceMemoResult(
        kind: _kind,
        title: title.isEmpty ? (_draft?.title ?? 'Voice memo') : title,
        content: content,
        tasks: todo ? _taskTexts : const [],
        taskItems: [
          if (!_asWritten)
            for (final t in _liveTasks)
              VoiceTaskOut(
                t.line,
                t.remind && t.when != null && t.when!.at.isAfter(now)
                    ? t.when!.at
                    : null,
              ),
        ],
        appendToId: todo ? _appendToId : null,
        spends: _moneyOut,
      ),
    );
  }

  void _discard() {
    _clearDraft();
    Navigator.of(context).pop();
  }

  void _keepTalking() {
    _recovered = false;
    _refineRun++;
    _refining = false;
    // Edited drafts keep their edits; the new take is added to them.
    if (_touched) _mergeFrom = _transcript.length;
    _listen();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _wordsIn.dispose();
    if (_phase == _Phase.listening || _phase == _Phase.preparing) {
      // Swiped away mid-memo: the draft is already saved; just stop the mic.
      _transcriber.cancel();
    }
    _title.dispose();
    _body.dispose();
    _transcriptCtrl.dispose();
    for (final t in _tasks) {
      t.ctrl.dispose();
    }
    for (final s in _spends) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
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
              AnimatedSwitcher(
                duration: AppMotion.duration(context, AppMotion.base),
                switchInCurve: AppMotion.decelerate,
                transitionBuilder: (child, a) =>
                    FadeTransition(opacity: a, child: child),
                child: KeyedSubtree(
                  key: ValueKey(_phase),
                  child: switch (_phase) {
                    _Phase.preparing => _preparing(context),
                    _Phase.listening => _listening(context),
                    _Phase.problem => _problemView(context),
                    _Phase.review => _review(context),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── listening ───────────────────────────────────────────────────────────

  Widget _preparing(BuildContext context) => const SizedBox(
    height: 180,
    child: Center(
      child: SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  );

  /// The words in [now] that were not in [was] fade in; a recogniser that
  /// rewrites its guess re-fades only from the first changed word.
  void _markArriving(String was, String now) {
    var same = 0;
    final max = was.length < now.length ? was.length : now.length;
    while (same < max && was.codeUnitAt(same) == now.codeUnitAt(same)) {
      same++;
    }
    if (same == now.length) return;
    // Back to the start of the word, so a word never half-fades.
    // A change mid-word re-fades that whole word, never half of it.
    if (now[same].trim().isNotEmpty) {
      while (same > 0 && now[same - 1].trim().isNotEmpty) {
        same--;
      }
    }
    _settled = same;
    if (MediaQuery.disableAnimationsOf(context)) {
      _wordsIn.value = 1;
    } else {
      _wordsIn.forward(from: 0);
    }
  }

  /// The live transcript with what the app understood lit up as it is said:
  /// money in the income colour, task cues and days or times in the accent
  /// (docs/VISUAL-IDENTITY.md, "Voice sheet").
  TextSpan _litTranscript(BuildContext context, String text) {
    final c = context.colors;
    final spans = <TextSpan>[];
    final v = _wordsIn.value;
    final settled = _settled.clamp(0, text.length);
    void add(int a, int b, Color color, FontWeight? weight) {
      if (b <= a) return;
      // Settled words, then the arriving ones: fading in, sharpening.
      final cut = settled.clamp(a, b);
      if (cut > a) {
        spans.add(
          TextSpan(
            text: text.substring(a, cut),
            style: TextStyle(color: color, fontWeight: weight),
          ),
        );
      }
      if (b > cut) {
        spans.add(
          TextSpan(
            text: text.substring(cut, b),
            style: TextStyle(
              fontWeight: weight,
              foreground: Paint()
                ..color = color.withValues(alpha: color.a * v)
                ..maskFilter = v >= 1
                    ? null
                    : MaskFilter.blur(BlurStyle.normal, 3 * (1 - v)),
            ),
          ),
        );
      }
    }

    var at = 0;
    for (final h in voiceHighlights(text, spends: _heardSoFar?.spends)) {
      add(at, h.start, c.fg, null);
      add(
        h.start,
        h.end,
        Color.lerp(
          h.mark == VoiceMark.money ? c.income : c.accent,
          c.fg,
          0.35,
        )!,
        FontWeight.w600,
      );
      at = h.end;
    }
    add(at, text.length, c.fg, null);
    return TextSpan(children: spans);
  }

  /// Listening, as in docs/home-redesign/final: what has been understood
  /// so far on top, the words large with what they mean tinted, the task
  /// and money cards appearing as they are said, then × / the input level /
  /// ✓.
  Widget _listening(BuildContext context) {
    final c = context.colors;
    final secs = _seconds;
    final height = MediaQuery.sizeOf(context).height;
    final heard = _heardSoFar;
    final into = widget.appendTo;
    final tasks = heard == null || (into != null && !into.isList)
        ? const <VoiceTask>[]
        : heard.kind == VoiceKind.todo || into != null
        ? heard.tasks
        : const <VoiceTask>[];
    final spends = heard == null || into != null
        ? const <VoiceSpend>[]
        : heard.spends;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _heardSummary(tasks.length, spends),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
                ),
              ),
            ),
            const SizedBox(width: 8),
            const _OnThisPhone(),
          ],
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: 92, maxHeight: height * 0.26),
          child: SingleChildScrollView(
            reverse: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: _transcript.isEmpty
                  ? Text(
                      // After a few silent seconds, say why nothing shows.
                      secs >= 4 && !_heardSound
                          ? 'Not hearing much yet. Hold the phone a little '
                                'closer, or speak up a bit.'
                          : 'Start talking. “New task…” starts a task; “spent 250 on '
                                'lunch” logs money.',
                      style: TextStyle(
                        fontSize: AppType.t15,
                        height: 1.45,
                        color: c.muted,
                      ),
                    )
                  : Semantics(
                      liveRegion: true,
                      child: AnimatedBuilder(
                        animation: _wordsIn,
                        builder: (context, _) => _LitText(
                          span: _litTranscript(context, _transcript),
                          marks: _marks(context, _transcript),
                          style: TextStyle(
                            fontSize: AppType.t22,
                            height: 1.45,
                            color: c.fg,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        if (tasks.isNotEmpty || spends.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height * 0.36),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (tasks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _sectionLabel(
                      context,
                      tasks.length == 1 ? 'TASK' : 'TASKS',
                    ),
                    for (var i = 0; i < tasks.length; i++)
                      _ResultCard(
                        key: ValueKey('heard-task-$i'),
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
                    const SizedBox(height: 8),
                    _sectionLabel(context, 'MONEY'),
                    for (var i = 0; i < spends.length; i++)
                      _ResultCard(
                        key: ValueKey('heard-money-$i'),
                        index: 0,
                        child: _CardBody(
                          icon: categoryIcon(spends[i].category),
                          tint: c.income,
                          title: _spendTitle(spends[i]),
                          subtitle: '${spends[i].category} · Today',
                          trailing:
                              '${spends[i].type == 'income' ? '+' : ''}'
                              '${widget.currencySymbol}${spends[i].amount}',
                        ),
                      ),
                  ],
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
              onPressed: _cancelTake,
            ),
            const SizedBox(width: 14),
            // Live input level: proof the mic is hearing you.
            Expanded(
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 44,
                  child: CustomPaint(
                    painter: _LevelPainter(
                      levels: List.of(_levels),
                      color: c.accent,
                      track: c.border,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            _RoundKey(
              icon: Icons.check_rounded,
              tooltip: 'Done',
              primary: true,
              lit: _transcript.isNotEmpty,
              onPressed: _done,
            ),
          ],
        ),
      ],
    );
  }

  /// "Listening…", then "Got it: 1 task, 2 expenses" as things are heard.
  String _heardSummary(int tasks, List<VoiceSpend> spends) =>
      _gotIt(tasks, spends) ?? 'Listening…';

  String _spendTitle(VoiceSpend e) {
    final t = e.note.trim().isEmpty ? e.category : e.note.trim();
    return t.isEmpty ? 'Money' : '${t[0].toUpperCase()}${t.substring(1)}';
  }

  /// The tinted shapes behind the words that were understood: the accent
  /// for tasks and times, green for money. Arriving words tint in with
  /// their fade.
  List<(int, int, Color)> _marks(BuildContext context, String text) {
    final c = context.colors;
    final v = _wordsIn.value;
    final settled = _settled.clamp(0, text.length);
    return [
      for (final h in voiceHighlights(text, spends: _heardSoFar?.spends))
        (
          h.start,
          h.end,
          (h.mark == VoiceMark.money ? c.income : c.accent).withValues(
            alpha: 0.2 * (h.end > settled ? v : 1),
          ),
        ),
    ];
  }

  Widget _problemView(BuildContext context) {
    final c = context.colors;
    final (title, body) = switch (_problem) {
      TranscriberProblem.permission => (
        'Microphone access is off',
        'Allow microphone access for Typed in your phone’s settings, then '
            'try again.',
      ),
      TranscriberProblem.language => (
        'No offline speech for this language',
        'Download it in Settings → System → Languages → On-device speech '
            'recognition, then try again.',
      ),
      _ => (
        'Voice memos need on-device speech',
        'This phone has no on-device speech recognition (it needs Android '
            '12 or later). Typed never sends your voice to the cloud.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.mic_off_outlined, size: 28, color: c.muted),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppType.t15,
              fontWeight: FontWeight.w600,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppType.t13_5,
              height: 1.4,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 18),
          if (widget.onTypeInstead == null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: c.muted),
                  child: const Text('Close'),
                ),
                const SizedBox(width: 8),
                _InkButton(label: 'Try again', onPressed: _listen),
              ],
            )
          else
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: c.muted),
                  child: const Text('Close'),
                ),
                TextButton(
                  onPressed: _listen,
                  style: TextButton.styleFrom(foregroundColor: c.fg),
                  child: const Text('Try again'),
                ),
                _InkButton(
                  label: 'Type instead',
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onTypeInstead!();
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }

  // ── review ──────────────────────────────────────────────────────────────

  Widget _review(BuildContext context) {
    final c = context.colors;
    final maxH = MediaQuery.sizeOf(context).height * 0.62;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: widget.appendTo != null
                  ? Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Adding to ${widget.appendTo!.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppType.t13_5,
                              fontWeight: FontWeight.w600,
                              color: c.muted,
                            ),
                          ),
                        ),
                        if (_offerAsWritten) ...[
                          const SizedBox(width: 8),
                          QuietChoice(
                            value: _asWritten ? 'text' : 'tasks',
                            onChanged: _setWritten,
                            options: const {
                              'tasks': 'As tasks',
                              'text': 'As written',
                            },
                          ),
                        ],
                      ],
                    )
                  : QuietChoice(
                      value: _kind.name,
                      onChanged: _setKind,
                      options: {
                        'note': 'Note',
                        'todo': 'To-do list',
                        // Offered when money was heard (or already chosen).
                        if (_spends.isNotEmpty || _kind == VoiceKind.expense)
                          'expense': 'Expense',
                      },
                    ),
            ),
            if (_refining)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: c.muted,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Refining…',
                    style: TextStyle(fontSize: AppType.t12, color: c.muted),
                  ),
                ],
              )
            else if (_refined)
              Text(
                'Shaped on this device',
                style: TextStyle(fontSize: AppType.t12, color: c.muted),
              )
            else if (_recovered)
              Text(
                'From your last memo',
                style: TextStyle(fontSize: AppType.t12, color: c.muted),
              ),
          ],
        ),
        const SizedBox(height: 8),
        // Expenses have no title; a note being added to keeps its own.
        if (_kind != VoiceKind.expense && widget.appendTo == null)
          TextField(
            controller: _title,
            onChanged: (_) => _titleEdited = _touched = true,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(
              fontSize: AppType.t22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: c.fg,
            ),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 8),
              hintText: 'Title',
            ),
          ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: SingleChildScrollView(
            child: _kind == VoiceKind.todo && _mixed
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionLabel(context, 'TASKS'),
                      _taskEditor(context),
                      const SizedBox(height: 10),
                      _sectionLabel(context, 'MONEY'),
                      _spendEditor(context),
                    ],
                  )
                : _kind == VoiceKind.todo
                ? _taskEditor(context)
                : _kind == VoiceKind.expense
                ? _spendEditor(context)
                : TextField(
                    controller: _body,
                    onChanged: (_) => _bodyEdited = _touched = true,
                    minLines: 3,
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    style: TextStyle(
                      fontSize: AppType.t15,
                      height: 1.5,
                      color: c.fg,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: 'Nothing was heard. Type instead?',
                      hintStyle: TextStyle(color: c.muted),
                    ),
                  ),
          ),
        ),
        if (_kind == VoiceKind.todo &&
            widget.lists.isNotEmpty &&
            widget.appendTo == null)
          _destination(context),
        _transcriptPanel(context),
        const SizedBox(height: 12),
        // The listening bar's shape: × (discard), keep talking in the
        // middle where the level was, ✓ to save.
        Row(
          children: [
            _RoundKey(
              icon: Icons.close_rounded,
              tooltip: 'Discard',
              onPressed: _discard,
            ),
            Expanded(
              child: Center(
                child: TextButton.icon(
                  onPressed: _keepTalking,
                  icon: const Icon(Icons.mic_none_rounded, size: 18),
                  label: const Text(
                    'Keep talking',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: TextButton.styleFrom(foregroundColor: c.fg),
                ),
              ),
            ),
            // ✓ lights up once there is something to add, and follows
            // every edit (the fields change without a rebuild).
            ListenableBuilder(
              listenable: Listenable.merge([
                _title,
                _body,
                for (final t in _tasks) t.ctrl,
                for (final e in _spends) e.amount,
              ]),
              builder: (context, _) => _RoundKey(
                icon: Icons.check_rounded,
                tooltip: widget.appendTo != null
                    ? 'Add'
                    : _kind == VoiceKind.expense
                    ? 'Log'
                    : 'Save',
                primary: true,
                lit: _hasSomethingToAdd,
                onPressed: _hasSomethingToAdd ? _save : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// "Save to: New list ▾" — add the tasks to an existing list instead.
  Widget _destination(BuildContext context) {
    final c = context.colors;
    final current = widget.lists
        .where((l) => l.id == _appendToId)
        .map((l) => l.title)
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Text(
            'Save to',
            style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: PopupMenuButton<String>(
              tooltip: 'Choose where the tasks go',
              onSelected: (id) =>
                  setState(() => _appendToId = id.isEmpty ? null : id),
              itemBuilder: (_) => [
                const PopupMenuItem(value: '', child: Text('A new list')),
                for (final l in widget.lists.take(8))
                  PopupMenuItem(value: l.id, child: Text(l.title)),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        current ?? 'A new list',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppType.t13_5,
                          fontWeight: FontWeight.w600,
                          color: c.fg,
                        ),
                      ),
                    ),
                    Icon(Icons.expand_more_rounded, size: 18, color: c.muted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The raw transcript behind a toggle: fix a misheard word, then
  /// re-shape the draft from it.
  Widget _transcriptPanel(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _showTranscript = !_showTranscript),
            icon: Icon(
              _showTranscript
                  ? Icons.expand_less_rounded
                  : Icons.subject_rounded,
              size: 18,
            ),
            label: Text(_showTranscript ? 'Hide transcript' : 'Transcript'),
            style: TextButton.styleFrom(foregroundColor: c.muted),
          ),
        ),
        if (_showTranscript) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            decoration: BoxDecoration(
              color: c.fg.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: TextField(
              controller: _transcriptCtrl,
              minLines: 2,
              maxLines: 6,
              style: TextStyle(
                fontSize: AppType.t15,
                height: 1.45,
                color: c.fg,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'What was heard',
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _reshape,
              style: TextButton.styleFrom(foregroundColor: c.fg),
              child: const Text('Re-shape from transcript'),
            ),
          ),
        ],
      ],
    );
  }

  /// Under each task: its date as a chip (tap to change, × to clear) and a
  /// reminder bell. Undated tasks get a quiet "Add date".
  Widget _whenRow(BuildContext context, _TaskEdit t) {
    final c = context.colors;
    final when = t.when;
    final canRemind = when != null && when.at.isAfter(DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.panel),
            onTap: () => _pickWhen(t),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: when == null
                    ? Colors.transparent
                    : c.fg.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(AppRadius.panel),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.event_rounded, size: 14, color: c.muted),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      when?.label ?? 'Add date',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppType.t12,
                        color: when == null ? c.muted : c.fg,
                        fontWeight: when == null
                            ? FontWeight.w400
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (when != null) ...[
                    const SizedBox(width: 4),
                    Semantics(
                      button: true,
                      label: 'Clear date',
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _touched = true;
                          t.when = null;
                          t.remind = false;
                        }),
                        child: Icon(
                          Icons.close_rounded,
                          size: 13,
                          color: c.muted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (when != null)
            IconButton(
              tooltip: !canRemind
                  ? 'That time has passed'
                  : t.remind
                  ? 'Reminder on'
                  : 'Remind me',
              visualDensity: VisualDensity.compact,
              onPressed: canRemind
                  ? () => setState(() {
                      _touched = true;
                      t.remind = !t.remind;
                    })
                  : null,
              icon: Icon(
                t.remind && canRemind
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 18,
                color: t.remind && canRemind ? c.fg : c.muted,
              ),
            ),
        ],
      ),
    );
  }

  /// Date, then (optionally) time. Cancelling the time keeps a date-only
  /// reminder at 9 AM.
  Future<void> _pickWhen(_TaskEdit t) async {
    final now = DateTime.now();
    final start = t.when?.day ?? DateTime(now.year, now.month, now.day);
    final day = await showDatePicker(
      context: context,
      initialDate: start.isBefore(DateTime(now.year, now.month, now.day))
          ? now
          : start,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: t.when?.hour ?? 9,
        minute: t.when?.minute ?? 0,
      ),
      helpText: 'Remind at (optional)',
    );
    if (!mounted) return;
    setState(() {
      _touched = true;
      t.when = time == null
          ? SpokenWhen(day)
          : SpokenWhen.fromDateTime(
              DateTime(day.year, day.month, day.day, time.hour, time.minute),
            );
      t.remind = true;
    });
  }

  /// Money heard in the memo: description, amount and category per row.
  Widget _spendEditor(BuildContext context) {
    final c = context.colors;
    final cats = [...kDefaultCategories, 'Income', 'Salary'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _spends.length; i++)
          _ResultCard(
            key: ObjectKey(_spends[i]),
            index: i,
            dropping: _dropping,
            padding: const EdgeInsets.fromLTRB(12, 6, 2, 6),
            child: Row(
              children: [
                _MoneyDot(
                  type: _spends[i].type,
                  category: _spends[i].category,
                  onSwitch: () => setState(() {
                    _touched = true;
                    _spends[i].switchType();
                  }),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _spends[i].note,
                        onChanged: (_) => _touched = true,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(
                          fontSize: AppType.t15,
                          fontWeight: FontWeight.w500,
                          color: c.fg,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.only(top: 6),
                          hintText: _spends[i].category,
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Category',
                        onSelected: (v) => setState(() {
                          _touched = true;
                          _spends[i].category = v;
                        }),
                        itemBuilder: (_) => [
                          for (final cat in cats)
                            PopupMenuItem(value: cat, child: Text(cat)),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _moneyMeta(
                                    _spends[i].category,
                                    _spends[i].type,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppType.t12,
                                    color: c.muted,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.expand_more_rounded,
                                size: 14,
                                color: c.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 96,
                  // The symbol sits against the digits, small and muted, in
                  // Roboto (the app fonts have no ₱; the fallback draws a
                  // CJK glyph). A field prefix would pin it to the far left.
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        widget.currencySymbol,
                        style: TextStyle(
                          fontSize: AppType.t12,
                          fontWeight: FontWeight.w500,
                          color: c.muted,
                          fontFamily: 'Roboto',
                          fontFamilyFallback: const ['Noto Sans', 'sans-serif'],
                        ),
                      ),
                      const SizedBox(width: 1),
                      Flexible(
                        child: IntrinsicWidth(
                          child: TextField(
                            controller: _spends[i].amount,
                            onChanged: (_) => _touched = true,
                            textAlign: TextAlign.end,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: TextStyle(
                              fontSize: AppType.t15,
                              fontWeight: FontWeight.w600,
                              color: _spends[i].type == 'income'
                                  ? c.income
                                  : c.fg,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: '0',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    _touched = true;
                    _spends.removeAt(i).dispose();
                  }),
                  icon: Icon(Icons.close_rounded, size: 16, color: c.muted),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _touched = true;
              _spends.add(
                _SpendEdit(
                  const VoiceSpend(amount: '', note: '', category: 'Other'),
                ),
              );
            }),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(_spends.isEmpty ? 'Add an expense' : 'Add another'),
            style: TextButton.styleFrom(foregroundColor: c.muted),
          ),
        ),
      ],
    );
  }

  Widget _taskEditor(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _tasks.length; i++)
          _ResultCard(
            key: ObjectKey(_tasks[i]),
            index: i,
            dropping: _dropping,
            padding: const EdgeInsets.fromLTRB(12, 8, 2, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: ExcludeSemantics(
                    child: _KindDot(
                      icon: taskIcon(_tasks[i].ctrl.text),
                      tint: c.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _tasks[i].ctrl,
                        onChanged: (_) => _touched = true,
                        // Wrap: a dated task ("… — Sun, Oct 25") ran off the edge.
                        minLines: 1,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(
                          fontSize: AppType.t15,
                          fontWeight: FontWeight.w500,
                          color: c.fg,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                      _whenRow(context, _tasks[i]),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove task',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    _touched = true;
                    _tasks.removeAt(i).ctrl.dispose();
                  }),
                  icon: Icon(Icons.close_rounded, size: 16, color: c.muted),
                ),
              ],
            ),
          ),
        TaskAddRow(
          dense: true,
          hint: _tasks.isEmpty ? 'Add the first task' : 'Add a task',
          onSubmit: (t) => setState(() {
            _touched = true;
            _tasks.add(_TaskEdit(t));
          }),
        ),
        if (_other.isNotEmpty) ...[
          const SizedBox(height: 14),
          const HomeLabel('NOT IN THE LIST'),
          for (var i = 0; i < _other.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.card),
              onTap: () => setState(() {
                _touched = true;
                final text = _other[i].replaceFirst(RegExp(r'[.!?]$'), '');
                _tasks.add(_TaskEdit(text));
                _other = List.of(_other)..removeAt(i);
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2, right: 10),
                      child: Icon(Icons.add_rounded, size: 16, color: c.muted),
                    ),
                    Expanded(
                      child: Text(
                        _other[i],
                        style: TextStyle(
                          fontSize: AppType.t13_5,
                          height: 1.4,
                          color: c.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// The solid ink key used for the sheet's primary action.
class _InkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const _InkButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        minimumSize: const Size(88, 44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}

/// A round key on the sheet's bottom bar: × on the left (46), ✓ on the
/// right (56). The ✓ sits grey until there is something to keep ([lit]),
/// then fills with the accent with a small spring pop.
class _RoundKey extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool primary;
  final bool lit;

  const _RoundKey({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.primary = false,
    this.lit = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final size = primary ? 56.0 : 46.0;
    final on = primary && lit;
    final quiet = c.fg.withValues(alpha: 0.08);
    return Tooltip(
      message: tooltip,
      child: AnimatedScale(
        scale: primary && !lit ? 0.94 : 1,
        duration: reduce
            ? Duration.zero
            : AppMotion.settle(AppMotion.fastSpatial),
        curve: AppMotion.curve(AppMotion.fastSpatial),
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            shape: const CircleBorder(),
            padding: EdgeInsets.zero,
            fixedSize: Size.square(size),
            minimumSize: Size.square(size),
            backgroundColor: on ? c.accent : quiet,
            foregroundColor: on ? c.onAccent : (primary ? c.muted : c.fg),
            disabledBackgroundColor: quiet,
            disabledForegroundColor: c.muted,
            animationDuration: reduce
                ? Duration.zero
                : AppMotion.effectsDuration,
          ),
          child: Icon(icon, size: primary ? 28 : 22, semanticLabel: tooltip),
        ),
      ),
    );
  }
}

/// "On this phone": the words are heard by the phone's own speech
/// recogniser, never sent anywhere.
class _OnThisPhone extends StatelessWidget {
  const _OnThisPhone();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Transcribed on this phone',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: c.income.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.airplanemode_active_rounded, size: 13, color: c.income),
            const SizedBox(width: 4),
            Text(
              'On this phone',
              style: TextStyle(
                fontSize: AppType.t12,
                fontWeight: FontWeight.w500,
                color: c.income,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The round icon on a voice card: the accent for a task, green for money.
class _KindDot extends StatelessWidget {
  final IconData icon;
  final Color tint;

  const _KindDot({required this.icon, required this.tint});

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
    child: Icon(icon, size: 20, color: context.colors.onAccent),
  );
}

/// The dot of a money card, which switches it between expense, income and
/// transfer when the guess was wrong.
class _MoneyDot extends StatelessWidget {
  final String type;
  final String category;
  final VoidCallback onSwitch;

  const _MoneyDot({
    required this.type,
    required this.category,
    required this.onSwitch,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${_typeName(type)}, tap for ${nextMoneyType(type)}',
    excludeSemantics: true,
    // Excluding the ink's semantics takes its tap with it.
    onTap: onSwitch,
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onSwitch,
      child: _KindDot(
        icon: switch (type) {
          'income' => Icons.south_west_rounded,
          kTransfer => Icons.swap_horiz_rounded,
          _ => categoryIcon(category),
        },
        tint: context.colors.income,
      ),
    ),
  );
}

String _typeName(String type) => '${type[0].toUpperCase()}${type.substring(1)}';

/// "Food · Today", "Salary · Income · Today", "Transfer · Today".
String _moneyMeta(String category, String type) => [
  category,
  if (type != 'expense' && category.toLowerCase() != type) _typeName(type),
  'Today',
].join(' · ');

/// "Got it: 1 task, 2 expenses, 1 income"; null when there is nothing yet.
String? _gotIt(int tasks, List<VoiceSpend> spends) {
  String n(int count, String one, String many) =>
      '$count ${count == 1 ? one : many}';
  int of(String type) => spends.where((e) => e.type == type).length;
  final parts = [
    if (tasks > 0) n(tasks, 'task', 'tasks'),
    if (of('expense') case final x when x > 0) n(x, 'expense', 'expenses'),
    if (of('income') case final x when x > 0) '$x income',
    if (of(kTransfer) case final x when x > 0) n(x, 'transfer', 'transfers'),
  ];
  return parts.isEmpty ? null : 'Got it: ${parts.join(', ')}';
}

/// A card heard while listening: icon, what it is, when or what kind, and
/// the amount for money.
class _CardBody extends StatelessWidget {
  /// Stands in for the plain [icon] dot when the card can be switched.
  final Widget? dot;
  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final String? trailing;

  const _CardBody({
    this.dot,
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        dot ?? _KindDot(icon: icon, tint: tint),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppType.t15,
                  fontWeight: FontWeight.w500,
                  color: c.fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: AppType.t12, color: c.muted),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          Text(
            trailing!,
            style: TextStyle(
              fontSize: AppType.t15,
              fontWeight: FontWeight.w600,
              color: c.fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

/// The transcript with a rounded tint behind each understood phrase, laid
/// out exactly as the text is so the tint sits under its words on every
/// line.
class _LitText extends StatelessWidget {
  final TextSpan span;
  final List<(int, int, Color)> marks;
  final TextStyle style;

  /// Only the first [shown] letters are drawn; the text is laid out whole,
  /// so nothing moves as they arrive.
  final int? shown;

  const _LitText({
    required this.span,
    required this.marks,
    required this.style,
    this.shown,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(
            style: DefaultTextStyle.of(context).style.merge(style),
            children: [span],
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: box.maxWidth);
        final rects = <(Rect, Color)>[
          for (final (start, end, color) in marks)
            for (final b in painter.getBoxesForSelection(
              TextSelection(baseOffset: start, extentOffset: end),
            ))
              (b.toRect(), color),
        ];
        final clip = shown == null
            ? null
            : _ShownClipper([
                if (shown! > 0)
                  for (final b in painter.getBoxesForSelection(
                    TextSelection(baseOffset: 0, extentOffset: shown!),
                  ))
                    b.toRect(),
              ]);
        painter.dispose();
        final words = Text.rich(span, style: style);
        return CustomPaint(
          painter: _MarkPainter(rects),
          child: clip == null ? words : ClipPath(clipper: clip, child: words),
        );
      },
    );
  }
}

class _ShownClipper extends CustomClipper<Path> {
  final List<Rect> rects;

  const _ShownClipper(this.rects);

  @override
  Path getClip(Size size) {
    final path = Path();
    for (final r in rects) {
      path.addRect(r);
    }
    return path;
  }

  @override
  bool shouldReclip(_ShownClipper old) => true;
}

class _MarkPainter extends CustomPainter {
  final List<(Rect, Color)> rects;

  const _MarkPainter(this.rects);

  @override
  void paint(Canvas canvas, Size size) {
    for (final (r, color) in rects) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(r.left - 4, r.top + 1, r.right + 4, r.bottom - 1),
          const Radius.circular(6),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => true;
}

/// A rolling row of thin bars: recent input loudness, newest on the right.
class _LevelPainter extends CustomPainter {
  final List<double> levels;
  final Color color;
  final Color track;

  _LevelPainter({
    required this.levels,
    required this.color,
    required this.track,
  });

  static const _bars = 40;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = 3.0;
    final w = ((size.width - gap * (_bars - 1)) / _bars).clamp(1.5, 4.0);
    final total = _bars * w + (_bars - 1) * gap;
    final left = (size.width - total) / 2;
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < _bars; i++) {
      final k = i - (_bars - levels.length);
      final v = k >= 0 ? levels[k] : 0.0;
      final h = (size.height * (0.12 + 0.88 * v)).clamp(2.0, size.height);
      final x = left + i * (w + gap) + w / 2;
      paint
        ..strokeWidth = w
        ..color = v > 0.05 ? color.withValues(alpha: 0.35 + 0.5 * v) : track;
      canvas.drawLine(
        Offset(x, (size.height - h) / 2),
        Offset(x, (size.height + h) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LevelPainter old) =>
      old.levels.length != levels.length ||
      (levels.isNotEmpty && old.levels.lastOrNull != levels.last);
}

/// One parsed result (a task or an expense) as a card that pops in: scale
/// from 0.9 and fade on the fast spatial spring, 40 ms after the one above.
/// Keyed by its edit object, so only new results pop.
class _ResultCard extends StatefulWidget {
  final int index;
  final Widget child;

  /// Saving: drop down and out, 30 ms after the card above.
  final bool dropping;
  final EdgeInsetsGeometry padding;

  const _ResultCard({
    super.key,
    required this.index,
    required this.child,
    this.dropping = false,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 14, 10),
  });

  @override
  State<_ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<_ResultCard>
    with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: AppMotion.settle(AppMotion.fastSpatial),
  );
  late final Animation<double> _spring = CurvedAnimation(
    parent: _in,
    curve: AppMotion.curve(AppMotion.fastSpatial),
  );
  late final AnimationController _out = AnimationController(
    vsync: this,
    duration: AppMotion.effectsDuration,
  );
  late final Animation<double> _drop = CurvedAnimation(
    parent: _out,
    curve: Curves.easeIn,
  );
  Timer? _delay;
  Timer? _dropDelay;

  @override
  void didUpdateWidget(_ResultCard old) {
    super.didUpdateWidget(old);
    if (widget.dropping && !old.dropping) {
      _dropDelay = Timer(
        Duration(milliseconds: 30 * widget.index.clamp(0, 6)),
        () {
          if (mounted) _out.forward();
        },
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _delay = Timer(Duration(milliseconds: 40 * widget.index.clamp(0, 6)), () {
      if (mounted) _in.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _in.value = 1;
  }

  @override
  void dispose() {
    _delay?.cancel();
    _dropDelay?.cancel();
    _in.dispose();
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: AnimatedBuilder(
        animation: Listenable.merge([_spring, _drop]),
        builder: (context, child) {
          final v = _spring.value;
          final d = _drop.value;
          return Opacity(
            opacity: (v * (1 - d)).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, 48 * d),
              child: Transform.scale(scale: 0.9 + 0.1 * v, child: child),
            ),
          );
        },
        child: Container(
          padding: widget.padding,
          decoration: BoxDecoration(
            color: c.fg.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(AppRadius.panel),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// The sheet's way in from the dock's + key: it rises from the bottom-right
/// corner, scaling up from 0.6 on the default spatial spring, and shrinks
/// back into it on the way out.
class _GrowFromCreate extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const _GrowFromCreate({required this.animation, required this.child});

  @override
  Widget build(BuildContext context) {
    final grow = CurvedAnimation(
      parent: animation,
      curve: AppMotion.curve(AppMotion.defaultSpatial),
      reverseCurve: AppMotion.effects,
    );
    return AnimatedBuilder(
      animation: grow,
      child: child,
      builder: (context, child) => Transform.scale(
        scale: 0.6 + 0.4 * grow.value,
        alignment: Alignment.bottomRight,
        child: child,
      ),
    );
  }
}
