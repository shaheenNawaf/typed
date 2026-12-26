import '../models/budget.dart';
import '../models/money_entry.dart';
import '../models/note.dart';
import '../voice/when_parser.dart';
import 'id.dart';
import 'markdown_display.dart';
import 'task_dates.dart';

class OnboardingData {
  final List<Note> notes;
  final List<Budget> budgets;

  const OnboardingData({required this.notes, required this.budgets});
}

/// Title of the one short guide a new workspace starts with.
const String kHowTypedWorksTitle = 'How Typed works';

/// The short guide, written as the rich note it is: a heading per idea.
/// [voice] is whether this device can listen.
String howTypedWorksContent({required bool voice}) =>
    '${voice ? _sayIt : _typeIt}\n\n'
    '## Home is today\n'
    'Up next is the next thing with a time. Swipe a task right to finish '
    'it, left to move it to tomorrow. Tap \u22ef to fold the week.\n\n'
    '## Steps inside a task\n'
    'In a list, open \u22ef and Edit as text, then indent a task two spaces '
    'under another: it becomes a step of that task.\n\n'
    '## Money until payday\n'
    'With a budget, Home shows what is left until your next payday. Payday '
    'and the budget are in Settings: on a phone, swipe up on the dock to '
    'find it.\n\n'
    '## Write anything\n'
    'Tap + for a note or a list. Just type, or start a line with - for a '
    'bullet, [] for a task, # for a heading. Aa has bold, highlight and '
    'more, and Image attaches a photo.\n';

const String _sayIt =
    '## Say it\n'
    'Hold + and talk, or tap +, then Task, and type: "call Mama at 3, spent '
    '180 on lunch". Tasks land on Home at their time, spending lands in '
    'Finance.';

const String _typeIt =
    '## Type it\n'
    'On a phone, tap +, then Task, and type: "call Mama at 3, spent 180 on '
    'lunch". Tasks land on Home at their time, spending lands in Finance.';

/// Id suffix of the example task list a new workspace starts with.
const String kStarterSuffix = '_starter';

const _sayExample = 'Hold + and say what’s on your mind';
const _typeExample = 'Tap + and type what’s on your mind';
const _finishExample = 'Swipe me right to finish';
const _moveExample = 'Swipe me left to move me to tomorrow';
const _planExample = 'Plan the weekend';
const _stepsExample = 'Tap “2 subtasks” to see the steps';
const _tickExample = 'Tick a step on its own';

/// Every line the example list has ever started with, dates left out.
const Set<String> kExampleTasks = {
  _sayExample,
  _typeExample,
  _finishExample,
  _moveExample,
  _planExample,
  _stepsExample,
  _tickExample,
};

/// The example lines in [content]: the first line matching each example.
/// Ticked and moved ones still count; an edited one is the user's own.
Set<int> _exampleLines(String content) {
  final items = parseChecklist(content);
  final found = <int>{};
  for (final text in kExampleTasks) {
    for (final i in items) {
      if (!found.contains(i.lineIndex) && stripTaskDate(i.text) == text) {
        found.add(i.lineIndex);
        break;
      }
    }
  }
  return found;
}

/// True when no example is still open.
bool examplesDone(String content) {
  final examples = _exampleLines(content);
  return !parseChecklist(content)
      .any((i) => !i.done && examples.contains(i.lineIndex));
}

/// [content] without the example lines. An example the user put a step of
/// their own under stays, so that step keeps its task.
String withoutExamples(String content) {
  final drop = _exampleLines(content);
  // Nested as the app nests them. Bottom up, so a kept step keeps its parent.
  final subsOf = checklistSubtasks(content, parseChecklist(content));
  for (final i in drop.toList()..sort((a, b) => b - a)) {
    if (subsOf[i]?.any((s) => !drop.contains(s.lineIndex)) ?? false) {
      drop.remove(i);
    }
  }
  if (drop.isEmpty) return content;
  final lines = content.split('\n');
  return [
    for (var i = 0; i < lines.length; i++)
      if (!drop.contains(i)) lines[i],
  ].join('\n');
}

/// The example tasks on a first day, each teaching one gesture, dated
/// around [now] so they show on Home: one Up next in about two hours, one
/// any time, one for the evening, one with subtasks. [voice] is whether
/// this device can listen; [capture] whether this screen has the + button.
Note createStarterTasks(
  DateTime now, {
  required bool voice,
  bool capture = true,
}) {
  final today = DateTime(now.year, now.month, now.day);
  var day = today;
  var hour = now.hour + 2;
  if (hour > 22) hour = now.hour + 1;
  if (hour > 22) {
    // Too late tonight: the examples wait for tomorrow morning.
    day = today.add(const Duration(days: 1));
    hour = 9;
  }
  String line(String text, SpokenWhen when) =>
      '- [ ] ${withTaskDate(text, when)}';
  final content = [
    if (capture)
      line(
        voice ? _sayExample : _typeExample,
        SpokenWhen(day, hour: hour, minute: 0, minutes: 30),
      ),
    line(_finishExample, SpokenWhen(day)),
    line(_moveExample, SpokenWhen(day, partOfDay: 'evening')),
    line(_planExample, SpokenWhen(day)),
    '  - [ ] $_stepsExample',
    '  - [ ] $_tickExample',
  ].join('\n');
  return Note(
    id: '${generateId('n')}$kStarterSuffix',
    title: 'Try these',
    content: content,
    tags: ['todo'],
    type: 'todo',
    createdAt: now,
    updatedAt: now,
  );
}

/// The "How Typed works" note, for a new workspace or from Settings.
Note createGuideNote(DateTime now, {required bool voice}) => Note(
  id: '${generateId('n')}_welcome',
  title: kHowTypedWorksTitle,
  content: howTypedWorksContent(voice: voice),
  tags: [],
  type: 'text',
  createdAt: now,
  updatedAt: now,
);

/// [capture] is whether this screen has the + button.
OnboardingData createOnboardingData({
  DateTime? at,
  required bool voice,
  bool capture = true,
}) {
  final now = at ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  final sampleFinance = Note(
    id: '${generateId('n')}_finance',
    title: 'Sample spending',
    content:
        'An example entry. Clear examples from Home when you log your own.\n',
    tags: ['finance'],
    type: 'expense',
    currency: 'PHP',
    amounts: [
      MoneyEntry(
        id: generateId('m'),
        amount: 18000,
        category: 'Food & Drink',
        date: today.add(Duration(hours: now.hour < 12 ? now.hour : 12)),
        note: 'Lunch',
        type: 'expense',
        currency: 'PHP',
        isDemo: true,
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );

  return OnboardingData(
    notes: [
      createStarterTasks(now, voice: voice, capture: capture),
      createGuideNote(now, voice: voice),
      sampleFinance,
    ],
    budgets: [
      Budget(
        id: generateId('b'),
        category: 'Food & Drink',
        limit: 1000000,
        currency: 'PHP',
        period: 'month',
        isDemo: true,
      ),
    ],
  );
}
