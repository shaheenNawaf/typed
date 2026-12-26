import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';

void main() {
  const spoken =
      'Example. “Call Mama at 3, spent 180 on lunch” becomes a task, '
      'Call Mama, today at 3 PM, and an expense, Lunch, 180 pesos.';

  Future<void> host(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
        ),
        home: const Scaffold(
          body: SingleChildScrollView(child: CaptureExample()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the example sorts itself into a task and money', (tester) async {
    await host(tester);
    for (final text in [
      CaptureExample.line,
      'TASK',
      'Call Mama',
      'Today · 3:00 PM',
      'MONEY',
      'Lunch',
      'Food · Today',
      '₱180',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('it reads as one sentence to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await host(tester);
    expect(find.bySemanticsLabel(spoken), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('it fits a small phone at large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await host(tester, size: const Size(360, 640));
    expect(tester.takeException(), isNull);
  });
}
