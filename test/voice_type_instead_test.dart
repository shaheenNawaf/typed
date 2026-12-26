import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/voice/transcriber.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';

/// A phone that cannot listen.
class FakeTranscriber implements Transcriber {
  int prepared = 0;

  @override
  Future<TranscriberProblem?> prepare() async {
    prepared++;
    return TranscriberProblem.unavailable;
  }

  @override
  Future<void> start({
    required void Function(String text) onText,
    required void Function(TranscriberProblem problem) onProblem,
    void Function(double level)? onLevel,
  }) async {}

  @override
  Future<String> stop() async => '';

  @override
  Future<void> cancel() async {}
}

void main() {
  late FakeTranscriber fake;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    fake = FakeTranscriber();
    VoiceMemo.createTranscriber = () => fake;
  });
  tearDown(VoiceMemo.reset);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    VoiceAppendTarget? appendTo,
    VoidCallback? onTypeInstead,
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
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => VoiceMemoSheet.show(
                context,
                appendTo: appendTo,
                onTypeInstead: onTypeInstead,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  testWidgets('a phone that cannot listen offers typing', (tester) async {
    var typed = 0;
    await open(tester, onTypeInstead: () => typed++);
    expect(find.text('Voice memos need on-device speech'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(fake.prepared, 2);
    expect(typed, 0);

    await tester.tap(find.text('Type instead'));
    await settle(tester);
    expect(typed, 1);
    expect(find.byType(VoiceMemoSheet), findsNothing);
  });

  testWidgets('dictating into a note offers only Close and Try again', (
    tester,
  ) async {
    await open(
      tester,
      appendTo: const VoiceAppendTarget('A note', isList: false),
    );
    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Type instead'), findsNothing);
  });

  testWidgets('the three choices fit a narrow phone at large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, onTypeInstead: () {}, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    for (final label in ['Close', 'Try again', 'Type instead']) {
      expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
    }
  });
}
