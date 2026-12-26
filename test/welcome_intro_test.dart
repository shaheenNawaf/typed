import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/screens/onboarding_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/widgets/the_dot.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';

/// The introduction's first page: the full stop types the example.
void main() {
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
        home: OnboardingScreen(
          onFinish: ({payday, budget}) {},
          now: DateTime(2026, 11, 7),
        ),
      ),
    );
  }

  CaptureProgress progress(WidgetTester tester) =>
      tester.widget<CaptureExample>(find.byType(CaptureExample)).progress!;

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  void expectWhole(WidgetTester tester) {
    final p = progress(tester);
    expect(p.typed, CaptureExample.line.length);
    expect(p.task, isTrue);
    expect(p.money, isTrue);
  }

  testWidgets('it types the line, and each result follows its words', (
    tester,
  ) async {
    await host(tester);
    expect(progress(tester).typed, 0);
    final at = {
      for (final p in CaptureExample.phrases) p.money: p.end,
    };
    var lastTyped = 0;
    int? taskAt;
    int? moneyAt;
    for (var t = 0; t < 8000; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      final p = progress(tester);
      expect(p.typed, greaterThanOrEqualTo(lastTyped));
      lastTyped = p.typed;
      if (p.task) taskAt ??= p.typed;
      if (p.money) moneyAt ??= p.typed;
    }
    expect(taskAt, greaterThanOrEqualTo(at[false]!));
    expect(taskAt, lessThan(at[true]!));
    expect(moneyAt, greaterThanOrEqualTo(at[true]!));
    expectWhole(tester);
    // The drops are gone; the dot itself stays in the logo.
    expect(find.byType(DotActor), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home again, it rests: nothing redraws until it blinks', (
    tester,
  ) async {
    await host(tester);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pump(const Duration(seconds: 6));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a touch shows everything at once', (tester) async {
    await host(tester);
    await run(tester, 2600);
    expect(progress(tester).typed, lessThan(CaptureExample.line.length));
    await tester.tapAt(const Offset(195, 120));
    await tester.pump();
    expectWhole(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final ms in [0, 200, 1500, 3000]) {
    testWidgets('Next works at once, $ms ms in', (tester) async {
      await host(tester);
      await run(tester, ms);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('When’s payday?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('coming back to it shows it whole, without a replay', (
    tester,
  ) async {
    await host(tester);
    await run(tester, 1000);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expectWhole(tester);
    await tester.pumpAndSettle();
    expectWhole(tester);
  });

  testWidgets('reduced motion shows it whole from the first frame', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await host(tester);
    expectWhole(tester);
    await tester.pump(const Duration(seconds: 8));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('turning the phone halfway through is fine', (tester) async {
    await host(tester);
    await run(tester, 2400);
    tester.view.physicalSize = const Size(844, 390);
    await run(tester, 1000);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expectWhole(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('it plays on a small phone at large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await host(tester, size: const Size(360, 640));
    await tester.pumpAndSettle();
    expectWhole(tester);
    expect(tester.takeException(), isNull);
  });
}
