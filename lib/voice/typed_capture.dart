import '../utils/date_format.dart';
import 'spend_parser.dart';
import 'voice_shaper.dart';
import 'when_parser.dart';

/// Where a typed line goes. [both] is a line with tasks and money in it
/// ("lunch 250 and call the bank").
enum CaptureKind { task, money, both, note }

/// What the capture box thinks a typed line is, and what each choice would
/// save. Every choice keeps the whole line: one that would drop words is
/// not offered.
class TypedCapture {
  /// The guess. The user can pick any other of [choices].
  final CaptureKind kind;

  /// Saved for [CaptureKind.task].
  final List<VoiceTask> tasks;

  /// Saved for [CaptureKind.money]; empty when there is no amount.
  final List<VoiceSpend> spends;

  /// Saved with [spends] for [CaptureKind.both]; empty otherwise.
  final List<VoiceTask> besideMoney;

  const TypedCapture({
    required this.kind,
    required this.tasks,
    this.spends = const [],
    this.besideMoney = const [],
  });

  List<CaptureKind> get choices => [
    if (besideMoney.isNotEmpty) CaptureKind.both,
    CaptureKind.task,
    if (spends.isNotEmpty && besideMoney.isEmpty) CaptureKind.money,
    CaptureKind.note,
  ];
}

/// Sorts a typed line with the voice rules plus what only typing needs:
/// people type "dentist friday 2pm", with no "I need to" in front. Instant,
/// no model. Unsure means a note, which keeps the words exactly.
TypedCapture guessCapture(String input, {DateTime? now}) {
  final date = now ?? DateTime.now();
  final line = input.replaceAll(RegExp(r'\s*\n\s*'), '. ').trim();
  final whole = _wholeLine(line, date);
  final draft = shapeVoiceMemo(line, now: date);
  // "title is…", "make it a note": spoken commands, not typed ones.
  final split = hasVoiceCommands(line) ? null : _split(draft, line, date);

  if (split != null && split.isNotEmpty && draft.spends.isNotEmpty) {
    return TypedCapture(
      kind: CaptureKind.both,
      tasks: [whole],
      spends: draft.spends,
      besideMoney: split,
    );
  }
  if (split != null && split.isNotEmpty) {
    return TypedCapture(kind: CaptureKind.task, tasks: split);
  }

  final words = line.split(RegExp(r'\s+')).length;
  final spends = split != null && draft.spends.isNotEmpty
      ? draft.spends
      // Money inside a longer thought: offered, never assumed.
      : words <= 8
      ? parseSpends(line)
      : const <VoiceSpend>[];
  final money = split != null && draft.spends.isNotEmpty;
  // "pay meralco 1200 on friday", "call 5551234": still to be done.
  final toDo = _contact.hasMatch(line) || _isAhead(line, date);
  final kind = money && !(toDo && !_alreadyPaid.hasMatch(line))
      ? CaptureKind.money
      : (money && toDo) || _readsAsTask(line, words, date)
      ? CaptureKind.task
      : CaptureKind.note;
  return TypedCapture(kind: kind, tasks: [whole], spends: spends);
}

/// The draft's tasks, or null when they would leave some of the line out.
/// Empty when the line has no tasks but nothing is left out either.
List<VoiceTask>? _split(VoiceDraft draft, String line, DateTime date) {
  SpokenWhen? lead;
  // "spent 180 for grab then lunch": a few words after "then" are the next
  // entry on its way, not something left out.
  final coming =
      draft.unfinished.isNotEmpty &&
      draft.spends.isNotEmpty &&
      draft.unfinished.split(' ').length <= 3;
  for (final said in draft.other.take(draft.other.length - (coming ? 1 : 0))) {
    // "Tomorrow, I need to call mom": the day is the task's.
    final day = parseWhenOnly(said, date);
    if (day == null) return null;
    lead ??= day;
  }
  final today = 'To-do — ${monthShort(date.month)} ${date.day}';
  if (draft.listTitle != today) {
    // With two tasks the shaper moves that day to the list's title.
    lead = parseSpokenWhen(line, date)?.when;
    if (lead == null || draft.listTitle != 'To-do — ${lead.label}') return null;
  }
  return [
    for (final t in draft.tasks) t.when == null ? VoiceTask(t.text, lead) : t,
  ];
}

/// The line as one task, its date taken out.
VoiceTask _wholeLine(String line, DateTime date) {
  final m = parseSpokenWhen(line, date);
  final text = m?.text ?? line;
  return VoiceTask(
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1),
    m?.when,
  );
}

/// The line names a later day. A bare clock time does not count: "lunch 250
/// at 1pm" was today. Read from midnight, so a passed time stays today.
bool _isAhead(String line, DateTime date) {
  final today = DateTime(date.year, date.month, date.day);
  final when = parseSpokenWhen(line, today)?.when;
  return when != null && when.day.isAfter(today);
}

bool _readsAsTask(String line, int words, DateTime date) {
  if (line.endsWith('?')) return false;
  if (_tagalogTask.hasMatch(line)) return true;
  // A short line with a day or time ("dentist friday 2pm") is a plan,
  // unless it tells what happened ("lunch with Jon friday was great").
  return words <= 8 &&
      !_statement.hasMatch(line) &&
      parseSpokenWhen(line, date) != null;
}

final _contact = RegExp(
  r'^(?:call|text|message|email|tawagan|i-?text|i-?chat)\b',
  caseSensitive: false,
);

final _alreadyPaid = RegExp(
  r'\b(?:spent|paid|bought|cost|got|received|earned|nagbayad|binayaran|bumili|binili|gumastos|nagastos|ginastos|nagpadala|natanggap|nakatanggap|binigyan|kinita|sumahod)\b',
  caseSensitive: false,
);

/// Tagalog verbs in the form used for something still to do. "Bumili" is
/// also "bought", so "bumili ako…" is left out.
final _tagalogTask = RegExp(
  r'^(?:(?:kailangan(?:\s+(?:ko|kong|nating|natin))?|dapat|wag\s+kalimutan(?:g)?|huwag\s+kalimutan(?:g)?)\s+\S+'
  r'|(?:tawagan|bilhin|bilhan|bayaran|kunin|kuhanin|ipadala|padalhan|linisin|labhan|hugasan|ayusin|ipaayos|gawin|tapusin|sunduin|ihatid|dalhin|puntahan|kausapin|tanungin|sabihan|isauli|ibalik|diligan|pakainin|lutuin|hanapin|basahin|sagutin'
  r'|i-?(?:text|email|chat|message|send|print|submit|check|book|cancel|renew|follow\s?up)'
  r'|mag-?(?:bayad|grocery|laba|linis|luto|pasa|padala|paalam|book|email|text|send|order|withdraw|deposit|renew|file)'
  r'|(?:bumili|kumuha|tumawag)(?!\s+(?:ako|kami|tayo|siya|sila|na)\b))\b\s+\S+)',
  caseSensitive: false,
);

final _statement = RegExp(
  r"^(?:i|i'm|im|we|he|she|they|it|it's|this|that|there|feeling|felt|so|good|happy)\b"
  r"|\b(?:was|were|is|are|am|had|has|went|got|said|liked|felt|did|didn'?t|yesterday|last|kahapon|kanina|idea)\b",
  caseSensitive: false,
);
