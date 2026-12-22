import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/models/note.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/voice/transcriber.dart';
import 'package:typed/widgets/editor.dart';

class _Fake implements Transcriber {
  void Function(String)? _onText;
  String _text = '';

  void say(String text) {
    _text = text;
    _onText?.call(text);
  }

  @override
  Future<TranscriberProblem?> prepare() async => null;

  @override
  Future<void> start({
    required void Function(String text) onText,
    required void Function(TranscriberProblem problem) onProblem,
    void Function(double level)? onLevel,
  }) async {
    _text = '';
    _onText = onText;
  }

  @override
  Future<String> stop() async => _text;

  @override
  Future<void> cancel() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final ch in ['com.z4yed.typed/widget', 'flutter_timezone']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
  }

  late _Fake fake;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    fake = _Fake();
    VoiceMemo.isSupported = () => true;
    VoiceMemo.createTranscriber = () => fake;
  });
  tearDown(VoiceMemo.reset);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<Note> pumpEditor(WidgetTester tester, Note note) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
        ),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Editor(
              note: note,
              onTitleChange: (_) {},
              onContentChange: (v) => setState(() => note.content = v),
              onImageAdded: (_) {},
              onTypeChange: (_) {},
              onCurrencyChange: (_) {},
              onAmountsChange: (_) {},
              onTagsChange: (_) {},
              onTogglePin: (_) {},
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    return note;
  }

  testWidgets('dictating into a list appends tasks', (tester) async {
    final note = await pumpEditor(
      tester,
      Note(
        id: 'g',
        title: 'Groceries',
        content: '- [ ] Milk',
        tags: const ['todo'],
        type: 'todo',
      ),
    );
    await tester.tap(find.byTooltip('Dictate'));
    await settle(tester);
    fake.say('I need to buy eggs and then buy bread.');
    await tester.tap(find.byTooltip('Done'));
    await settle(tester);

    expect(find.text('Adding to Groceries'), findsOneWidget);
    await tester.tap(find.byTooltip('Add'));
    await settle(tester);
    expect(note.content, '- [ ] Milk\n- [ ] Buy eggs\n- [ ] Buy bread\n');
  });

  testWidgets('dictating into a note appends a paragraph', (tester) async {
    final note = await pumpEditor(
      tester,
      Note(id: 'n', title: 'Talk', content: 'First thought.', tags: const []),
    );
    await tester.tap(find.byTooltip('Dictate'));
    await settle(tester);
    fake.say('Sync is the hard part, not storage.');
    await tester.tap(find.byTooltip('Done'));
    await settle(tester);
    await tester.tap(find.byTooltip('Add'));
    await settle(tester);
    expect(
      note.content,
      'First thought.\n\nSync is the hard part, not storage.\n',
    );
  });

  testWidgets(
    'dictating into a formatted note keeps the formatting and shows the words',
    // A sentence that is not a task stays a paragraph: see the test above.
    (tester) async {
      final note = Note(id: 'r', title: 'Trip', content: '', tags: const []);
      note.doc = [
        {'insert': 'Pack'},
        {
          'insert': '\n',
          'attributes': {'header': 2},
        },
        {
          'insert': 'Jacket',
          'attributes': {'bold': true},
        },
        {
          'insert': '\n',
          'attributes': {'list': 'unchecked'},
        },
      ];
      await pumpEditor(tester, note);
      await tester.tap(find.byTooltip('Dictate'));
      await settle(tester);
      fake.say('Bring cash for the jeepney.');
      await tester.tap(find.byTooltip('Done'));
      await settle(tester);
      await tester.tap(find.byTooltip('Add'));
      await settle(tester);

      // Said like a task, so it lands as a task: a real checkbox here.
      expect(
        note.content,
        '## Pack\n- [ ] Jacket\n\n- [ ] Bring cash for the jeepney\n',
      );
      expect(note.lines.last.block, {'list': 'unchecked'});
      // The heading and the bold task survive.
      expect(note.lines[0].block, {'header': 2});
      expect(note.lines[1].ops.single['attributes'], {'bold': true});
      // The open editor shows the new words, with the formatting.
      final q = tester.widget<QuillEditor>(find.byType(QuillEditor)).controller;
      expect(
        q.document.toPlainText(),
        'Pack\nJacket\n\nBring cash for the jeepney\n',
      );
      expect(q.document.toDelta().toJson()[2]['attributes'], {'bold': true});
    },
  );

  testWidgets(
    'dictating into a note: As written keeps task-like words as text',
    (tester) async {
      final note = Note(
        id: 'w',
        title: 'Trip',
        content: 'Leaving Friday.\n',
        tags: const [],
      );
      await pumpEditor(tester, note);
      await tester.tap(find.byTooltip('Dictate'));
      await settle(tester);
      fake.say('The bus is at six. I need to bring cash for the jeepney.');
      await tester.tap(find.byTooltip('Done'));
      await settle(tester);

      // Some of it sounded like a task, so both choices are offered.
      expect(find.text('As tasks'), findsOneWidget);
      await tester.tap(find.text('As written'));
      await settle(tester);
      await tester.tap(find.byTooltip('Add'));
      await settle(tester);

      expect(
        note.content,
        'Leaving Friday.\n\n'
        'The bus is at six. I need to bring cash for the jeepney.\n',
      );
      expect(note.lines.every((l) => l.block.isEmpty), isTrue);
    },
  );

  testWidgets('dictating into a note with no tasks heard offers no choice', (
    tester,
  ) async {
    final note = Note(id: 'n', title: 'Trip', content: '', tags: const []);
    await pumpEditor(tester, note);
    await tester.tap(find.byTooltip('Dictate'));
    await settle(tester);
    fake.say('The bus is at six.');
    await tester.tap(find.byTooltip('Done'));
    await settle(tester);
    expect(find.text('As written'), findsNothing);
    await tester.tap(find.byTooltip('Add'));
    await settle(tester);
    expect(note.content, 'The bus is at six.\n');
  });

  testWidgets('a voice note opens as plain paragraphs, nothing reformatted', (
    tester,
  ) async {
    // What the voice sheet saves for a note: the words, as paragraphs.
    final note = await pumpEditor(
      tester,
      Note(
        id: 'v',
        title: 'Supplier call',
        content:
            'They can deliver the chairs by the 20th.\n\n'
            'Price holds if we confirm this week.',
        tags: const ['voice'],
      ),
    );
    final q = tester.widget<QuillEditor>(find.byType(QuillEditor)).controller;
    expect(
      q.document.toPlainText(),
      'They can deliver the chairs by the 20th.\n\n'
      'Price holds if we confirm this week.\n',
    );
    expect(note.lines.every((l) => l.block.isEmpty), isTrue);
  });
}
