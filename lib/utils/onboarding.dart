import '../models/budget.dart';
import '../models/money_entry.dart';
import '../models/note.dart';
import '../voice/when_parser.dart';
import 'id.dart';
import 'task_dates.dart';

class OnboardingData {
  final List<Note> notes;
  final List<Budget> budgets;

  const OnboardingData({required this.notes, required this.budgets});
}

/// Title of the one short guide a new workspace starts with.
const String kHowTypedWorksTitle = 'How Typed works';

/// The short guide, written as the rich note it is: a heading per idea.
const String kHowTypedWorksContent =
    '## Say it\n'
    'Hold + and talk: "call Mama at 3, spent 180 on lunch". Tasks land on '
    'Home at their time, spending lands in Finance.\n\n'
    '## Home is today\n'
    'Up next is the next thing with a time. Swipe a task right to finish '
    'it, left to move it to tomorrow. Tap \u22ef to fold the week.\n\n'
    '## Steps inside a task\n'
    'In a list, open \u22ef and Edit as text, then indent a task two spaces '
    'under another: it becomes a step of that task.\n\n'
    '## Money until payday\n'
    'Home shows what is left until your next payday. Tap the money line to '
    'change payday or the budget.\n\n'
    '## Write anything\n'
    'Tap + for a note or a list. Just type, or start a line with - for a '
    'bullet, [] for a task, # for a heading. Aa has bold, highlight and '
    'more, and Image attaches a photo.\n\n'
    'The examples on Home go away once done, or clear them from Home.\n';

/// Id suffix of the example task list a new workspace starts with.
const String kStarterSuffix = '_starter';

/// The example tasks on a first day, each teaching one gesture, dated
/// around [now] so they show on Home: one Up next in about two hours, one
/// any time, one for the evening, one with subtasks.
Note createStarterTasks(DateTime now) {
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
    line(
      'Hold + and say what’s on your mind',
      SpokenWhen(day, hour: hour, minute: 0, minutes: 30),
    ),
    line('Swipe me right to finish', SpokenWhen(day)),
    line(
      'Swipe me left to move me to tomorrow',
      SpokenWhen(day, partOfDay: 'evening'),
    ),
    line('Plan the weekend', SpokenWhen(day)),
    '  - [ ] Tap “2 subtasks” to see the steps',
    '  - [ ] Tick a step on its own',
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

OnboardingData createOnboardingData([DateTime? at]) {
  final now = at ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  final how = Note(
    id: '${generateId('n')}_welcome',
    title: kHowTypedWorksTitle,
    content: kHowTypedWorksContent,
    tags: [],
    type: 'text',
    createdAt: now,
    updatedAt: now,
  );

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
    notes: [createStarterTasks(now), how, sampleFinance],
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
