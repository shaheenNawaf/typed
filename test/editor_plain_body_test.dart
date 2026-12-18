import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  TextField body(WidgetTester tester) => tester.widget<TextField>(
    find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.hintText ?? '').startsWith('Start writing'),
    ),
  );

  testWidgets('an image is a thumbnail under the text, never base64 in it', (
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

    expect(body(tester).controller!.text, 'Lunch with the team');
    expect(find.bySemanticsLabel('Image 1 of 1'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    // Typing keeps the image, attached at the end.
    await tester.enterText(find.byType(TextField).last, 'Lunch with Ana');
    await tester.pump();
    expect(note.content, 'Lunch with Ana\n\n![image]($_png)\n');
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

  testWidgets('Task starts a task line on its own line', (tester) async {
    final note = await pumpEditor(
      tester,
      Note(id: 't', title: 'Plan', content: 'Things for Saturday', tags: []),
    );

    await tester.tap(find.text('Task'));
    await tester.pump();
    await tester.enterText(
      find.byType(TextField).last,
      '${body(tester).controller!.text}Call the plumber',
    );
    await tester.pump();
    expect(note.content, 'Things for Saturday\n- [ ] Call the plumber');
  });
}
