import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/widgets/editor_toolbar.dart';

void main() {
  Widget wrap({required VoidCallback onAddTask, VoidCallback? onImagePick}) =>
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 390,
              child: EditorToolbar(
                onAddTask: onAddTask,
                onImagePick: onImagePick,
                wordCount: 12,
              ),
            ),
          ),
        ),
      );

  testWidgets('one fixed row: Task, Image and the word count', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var tasks = 0;
    await tester.pumpWidget(wrap(onAddTask: () => tasks++, onImagePick: () {}));

    expect(find.text('Task'), findsOneWidget);
    expect(find.text('Image'), findsOneWidget);
    expect(find.text('12 w'), findsOneWidget);
    // No formatting, preview or expand controls.
    for (final gone in ['H2', 'Preview', 'Raw', 'Styled']) {
      expect(find.text(gone), findsNothing);
    }
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    expect(tester.getSize(find.byType(EditorToolbar)).height, 60);

    await tester.tap(find.text('Task'));
    expect(tasks, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without an image picker, only Task shows', (tester) async {
    await tester.pumpWidget(wrap(onAddTask: () {}));
    expect(find.text('Image'), findsNothing);
    expect(find.text('Task'), findsOneWidget);
  });
}
