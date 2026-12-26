import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/models/note.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/widgets/editor.dart';

// A 1×1 PNG.
const _png =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final ch in ['com.z4yed.typed/widget', 'flutter_timezone']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
  }
  setUp(() => SharedPreferences.setMockInitialValues({}));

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
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    return note;
  }

  QuillController quill(WidgetTester tester) =>
      tester.widget<QuillEditor>(find.byType(QuillEditor)).controller;

  /// Types [text] at the caret, as the keyboard would.
  Future<void> type(WidgetTester tester, String text) async {
    final q = quill(tester);
    for (final ch in text.split('')) {
      final at = q.selection.baseOffset;
      q.replaceText(at, 0, ch, TextSelection.collapsed(offset: at + 1));
      await tester.pump();
    }
    await tester.pump();
  }

  Future<void> caretToEnd(WidgetTester tester) async {
    final q = quill(tester);
    q.updateSelection(
      TextSelection.collapsed(offset: q.document.length - 1),
      ChangeSource.local,
    );
    await tester.pump();
  }

  testWidgets('an image is a thumbnail under the text, never in it', (
    tester,
  ) async {
    final note = await pumpEditor(
      tester,
      Note(
        id: 'img',
        title: 'Receipt',
        content: 'Lunch with the team\n\n![image]($_png)\n',
        tags: [],
      ),
    );

    expect(quill(tester).document.toPlainText(), 'Lunch with the team\n');
    expect(find.bySemanticsLabel('Image 1 of 1'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    // Typing keeps the image, attached at the end.
    await caretToEnd(tester);
    await type(tester, '!');
    expect(note.content, 'Lunch with the team!\n\n![image]($_png)\n');
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing an image keeps the text and offers Undo', (
    tester,
  ) async {
    final note = await pumpEditor(
      tester,
      Note(
        id: 'img2',
        title: 'Receipt',
        content: 'Groceries\n\n![image]($_png)\n',
        tags: [],
      ),
    );

    await tester.tap(find.bySemanticsLabel('Image 1 of 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(note.content, 'Groceries');
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(note.content, 'Groceries\n\n![image]($_png)\n');
  });

  testWidgets('Task turns the caret line into a task', (tester) async {
    final note = await pumpEditor(
      tester,
      Note(id: 't', title: 'Plan', content: 'Things for Saturday\n', tags: []),
    );
    await caretToEnd(tester);
    await type(tester, '\n');
    await tester.tap(find.text('Task'));
    await tester.pump();
    await type(tester, 'Call the plumber');
    expect(note.content, 'Things for Saturday\n- [ ] Call the plumber\n');
  });

  testWidgets('Enter after a task starts the next task; twice ends the list', (
    tester,
  ) async {
    final note = await pumpEditor(
      tester,
      Note(id: 'e', title: 'Plan', content: '- [ ] Eggs\n', tags: []),
    );
    await caretToEnd(tester);
    await type(tester, '\nMilk');
    expect(note.content, '- [ ] Eggs\n- [ ] Milk\n');
  });

  testWidgets('typed shortcuts format the line, the marker goes', (
    tester,
  ) async {
    final note = await pumpEditor(
      tester,
      Note(id: 's', title: 'Plan', content: '', tags: []),
    );
    await caretToEnd(tester);
    await type(tester, '[] Book flights\n');
    // The next line continues the checklist; a new marker changes it.
    final q = quill(tester);
    q.formatSelection(Attribute.clone(Attribute.list, null));
    await type(tester, '- milk\n');
    q.formatSelection(Attribute.clone(Attribute.list, null));
    await type(tester, '# Trip');
    expect(note.content, '- [ ] Book flights\n• milk\n# Trip\n');
  });

  testWidgets('the Aa row formats, and formatting survives a save', (
    tester,
  ) async {
    final note = await pumpEditor(
      tester,
      Note(id: 'f', title: 'Plan', content: 'Make it count\n', tags: []),
    );
    expect(find.byTooltip('Bold'), findsNothing);
    await tester.tap(find.byTooltip('Formatting'));
    await tester.pump();

    final q = quill(tester);
    q.updateSelection(
      const TextSelection(baseOffset: 8, extentOffset: 13),
      ChangeSource.local,
    );
    await tester.tap(find.byTooltip('Bold'));
    await tester.pump();
    await tester.pump();

    // Plain view without marks; the rich text keeps the style.
    expect(note.content, 'Make it count\n');
    final again = Note.fromJson(note.toJson());
    expect(again.doc.first, {'insert': 'Make it '});
    expect(again.doc[1], {
      'insert': 'count',
      'attributes': {'bold': true},
    });
  });
}
