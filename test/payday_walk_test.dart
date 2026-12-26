import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/screens/onboarding_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/cutoff.dart';
import 'package:typed/widgets/payday_walk.dart';

/// The introduction's payday page: the dot walks to the next payday.
void main() {
  Future<void> host(
    WidgetTester tester, {
    DateTime? now,
    PaydaySettings payday = PaydaySettings.standard,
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
          key: UniqueKey(),
          onFinish: ({payday, budget}) {},
          initialPayday: payday,
          now: now ?? DateTime(2026, 11, 7, 18),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pump();
    // The page is built once the slide has begun.
    await tester.pump(const Duration(milliseconds: 16));
  }

  PaydayWalkState walk(WidgetTester tester) =>
      tester.state<PaydayWalkState>(find.byType(PaydayWalk));

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('it walks one day at a time and arrives on payday', (
    tester,
  ) async {
    await host(tester);
    expect(walk(tester).walked, 0);
    expect(walk(tester).arrived, isFalse);
    final seen = <int>{};
    for (var t = 0; t < 4500; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      seen.add(walk(tester).walked);
    }
    // Sat, Nov 7 to Sun, Nov 15.
    expect(seen, {0, 1, 2, 3, 4, 5, 6, 7, 8});
    expect(walk(tester).arrived, isTrue);
    expect(find.textContaining('in 8 days'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('another schedule is counted again from today', (tester) async {
    await host(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('10th & 25th'));
    await tester.pump();
    expect(walk(tester).walked, 0);
    await tester.pumpAndSettle();
    expect(walk(tester).walked, 3);
    expect(walk(tester).arrived, isTrue);
  });

  testWidgets('stepping the day of the month goes straight there', (
    tester,
  ) async {
    await host(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Once a month'));
    await tester.pumpAndSettle();
    for (var i = 1; i <= 3; i++) {
      await tester.tap(find.byTooltip('Later'));
      await tester.pump(const Duration(milliseconds: 40));
      expect(walk(tester).arrived, isTrue);
      expect(walk(tester).walked, 8 + i);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new choice in the middle of a walk starts that one', (
    tester,
  ) async {
    await host(tester);
    await run(tester, 1500);
    expect(walk(tester).arrived, isFalse);
    await tester.tap(find.text('10th & 25th'));
    await run(tester, 200);
    expect(walk(tester).walked, 0);
    await tester.tap(find.text('15th & 30th'));
    await tester.pumpAndSettle();
    expect(walk(tester).walked, 8);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a touch ends the walk at payday', (tester) async {
    await host(tester);
    await run(tester, 1300);
    expect(walk(tester).arrived, isFalse);
    await tester.tapAt(const Offset(195, 60));
    await tester.pump();
    expect(walk(tester).arrived, isTrue);
    expect(walk(tester).walked, 8);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('coming back shows it done, without a replay', (tester) async {
    await host(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(walk(tester).arrived, isTrue);
    await tester.pumpAndSettle();
    expect(walk(tester).arrived, isTrue);
  });

  testWidgets('reduced motion shows it done, also after a new choice', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await host(tester);
    await tester.pump();
    expect(walk(tester).arrived, isTrue);
    await tester.tap(find.text('10th & 25th'));
    await tester.pump();
    expect(walk(tester).arrived, isTrue);
    expect(walk(tester).walked, 3);
    expect(tester.takeException(), isNull);
  });

  // Payday tomorrow; payday today (the next one counts); a whole month
  // away; across New Year; the last day of a leap February.
  for (final (now, days, expected) in [
    (DateTime(2026, 11, 14, 9), [15, 30], 1),
    (DateTime(2026, 11, 15, 9), [15, 30], 15),
    (DateTime(2026, 10, 31, 9), [31], 30),
    (DateTime(2026, 12, 31, 23, 59), [31], 31),
    (DateTime(2028, 2, 20, 9), [15, 31], 9),
  ]) {
    testWidgets('${now.month}/${now.day} to $days is $expected days', (
      tester,
    ) async {
      await host(tester, now: now, payday: PaydaySettings(days));
      await tester.pumpAndSettle();
      expect(walk(tester).walked, expected);
      expect(walk(tester).arrived, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('it plays on a small phone at large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await host(tester, size: const Size(360, 640));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(walk(tester).arrived, isTrue);
  });
}
