import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/screens/onboarding_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/cutoff.dart';

typedef _Call = ({PaydaySettings? payday, int? budget});

void main() {
  const nothing = (payday: null, budget: null);

  Future<List<_Call>> host(
    WidgetTester tester, {
    PaydaySettings initialPayday = PaydaySettings.standard,
    CutoffBudget? initialBudget,
    Size size = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final calls = <_Call>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
        ),
        home: OnboardingScreen(
          onFinish: ({payday, budget}) =>
              calls.add((payday: payday, budget: budget)),
          initialPayday: initialPayday,
          initialBudget: initialBudget,
          now: DateTime(2026, 11, 7),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return calls;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) => tap(tester, find.text('Next'));

  Future<void> toBudget(WidgetTester tester) async {
    await next(tester);
    await next(tester);
  }

  testWidgets('three pages: welcome, payday, budget', (tester) async {
    await host(tester);
    expect(find.text('Typed'), findsOneWidget);
    expect(
      find.text('Notes, tasks and money, in one quiet place.'),
      findsOneWidget,
    );
    await next(tester);
    expect(find.text('When’s payday?'), findsOneWidget);
    await next(tester);
    expect(find.text('Budget until payday'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
  });

  testWidgets('changing nothing passes nothing', (tester) async {
    final calls = await host(tester);
    await toBudget(tester);
    await tap(tester, find.text('Get started'));
    expect(calls, [nothing]);
  });

  testWidgets('skip on the first page passes nothing', (tester) async {
    final calls = await host(tester);
    await tap(tester, find.text('Skip'));
    expect(calls, [nothing]);
  });

  testWidgets('a picked payday survives a skip on the next page', (
    tester,
  ) async {
    final calls = await host(tester);
    await next(tester);
    await tap(tester, find.text('10th & 25th'));
    await next(tester);
    await tap(tester, find.text('Skip'));
    expect(calls.single.payday!.days, [10, 25]);
    expect(calls.single.budget, isNull);
  });

  testWidgets('once a month steps to any day', (tester) async {
    final calls = await host(tester);
    await next(tester);
    await tap(tester, find.text('Once a month'));
    await tap(tester, find.byTooltip('Later'));
    await tap(tester, find.text('Skip'));
    expect(calls.single.payday!.days, [16]);
  });

  testWidgets('a budget shows its daily amount and is passed in minor units', (
    tester,
  ) async {
    final calls = await host(tester);
    await toBudget(tester);
    await tester.enterText(find.byType(TextField), '16000');
    await tester.pumpAndSettle();
    expect(find.textContaining('₱1,000'), findsOneWidget);
    await tap(tester, find.text('Get started'));
    expect(calls, [(payday: null, budget: 1600000)]);
  });

  testWidgets('a replay shows the current settings and leaves them alone', (
    tester,
  ) async {
    final calls = await host(
      tester,
      initialPayday: const PaydaySettings([10, 25]),
      initialBudget: const CutoffBudget(1234567, 'PHP'),
    );
    await next(tester);
    expect(find.textContaining('Tue, Nov 10'), findsOneWidget);
    await next(tester);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '12346',
    );
    await tap(tester, find.text('Get started'));
    expect(calls, [nothing]);
  });

  testWidgets('emptying the budget on a replay removes it', (tester) async {
    final calls = await host(
      tester,
      initialPayday: const PaydaySettings([10, 25]),
      initialBudget: const CutoffBudget(1234567, 'PHP'),
    );
    await toBudget(tester);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Get started'));
    expect(calls, [(payday: null, budget: 0)]);
  });

  testWidgets('a double tap finishes once', (tester) async {
    final calls = await host(tester);
    await toBudget(tester);
    await tester.tap(find.text('Get started'));
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(calls, hasLength(1));
  });

  testWidgets('back goes to the page before', (tester) async {
    final platform = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platform.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final calls = await host(tester);
    await next(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Typed'), findsOneWidget);
    expect(calls, isEmpty);
    expect(platform, isNot(contains('SystemNavigator.pop')));

    // Back on the first page leaves the app.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(platform, contains('SystemNavigator.pop'));
    expect(calls, isEmpty);
  });

  testWidgets('next and back jump when motion is reduced', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final calls = await host(tester);
    await next(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('When’s payday?'), findsOneWidget);
    await next(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Budget until payday'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('When’s payday?'), findsOneWidget);
    expect(find.text('Budget until payday'), findsNothing);
    expect(calls, isEmpty);
  });

  testWidgets('enter goes on, escape skips', (tester) async {
    final calls = await host(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('When’s payday?'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(calls, [nothing]);
  });

  testWidgets('every page fits a small phone at large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await host(tester, size: const Size(360, 640));
    expect(tester.takeException(), isNull);
    expect(find.text('Next').hitTestable(), findsOneWidget);
    await next(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Next').hitTestable(), findsOneWidget);
    await next(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Get started').hitTestable(), findsOneWidget);
  });

  for (final ms in [120, 200, 300]) {
    testWidgets('a second tap on Next after $ms ms keeps the budget page', (
      tester,
    ) async {
      final calls = await host(tester);
      await next(tester);
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
      expect(find.text('Budget until payday'), findsOneWidget);
      await tap(tester, find.text('Get started'));
      expect(calls, [nothing]);
    });
  }

  testWidgets('back during a slide goes back, and Next still works', (
    tester,
  ) async {
    final calls = await host(tester);
    await next(tester);
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('When’s payday?'), findsOneWidget);
    await next(tester);
    expect(find.text('Budget until payday'), findsOneWidget);
    expect(calls, isEmpty);
  });

  const notAnAmount = 'Enter an amount, like 10000.';

  testWidgets('a budget of 0 is refused until corrected', (tester) async {
    final calls = await host(tester);
    await toBudget(tester);
    await tester.enterText(find.byType(TextField), '0');
    await tester.pumpAndSettle();
    expect(find.text(notAnAmount), findsNothing);
    await tap(tester, find.text('Get started'));
    expect(calls, isEmpty);
    expect(find.text(notAnAmount), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    await tester.enterText(find.byType(TextField), '5000');
    await tester.pumpAndSettle();
    expect(find.text(notAnAmount), findsNothing);
    await tap(tester, find.text('Get started'));
    expect(calls, [(payday: null, budget: 500000)]);
  });

  testWidgets('Enter refuses a budget of 0 too', (tester) async {
    final calls = await host(tester);
    await toBudget(tester);
    await tester.enterText(find.byType(TextField), '0');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.text(notAnAmount), findsOneWidget);
  });

  testWidgets('skip and escape leave a budget of 0 alone', (tester) async {
    for (final escape in [false, true]) {
      // A screen of its own each time.
      await tester.pumpWidget(const SizedBox());
      final calls = await host(tester);
      await toBudget(tester);
      await tester.enterText(find.byType(TextField), '0');
      await tester.pumpAndSettle();
      if (escape) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      } else {
        await tap(tester, find.text('Skip'));
      }
      expect(calls, [nothing]);
    }
  });

  testWidgets('a 0 that is then emptied still clears the budget', (
    tester,
  ) async {
    final calls = await host(
      tester,
      initialBudget: const CutoffBudget(1234567, 'PHP'),
    );
    await toBudget(tester);
    await tester.enterText(find.byType(TextField), '0');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Get started'));
    expect(calls, isEmpty);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text(notAnAmount), findsNothing);
    await tap(tester, find.text('Get started'));
    expect(calls, [(payday: null, budget: 0)]);
  });
}
