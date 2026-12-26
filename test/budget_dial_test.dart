import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/screens/onboarding_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/cutoff.dart';
import 'package:typed/widgets/budget_dial.dart';
import 'package:typed/widgets/rolling_amount.dart';

typedef _Call = ({PaydaySettings? payday, int? budget});

/// The introduction's budget page: an amount on a ruler, or typed.
void main() {
  const nothing = (payday: null, budget: null);
  final ruler = find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == 'Budget ruler',
  );

  Future<List<_Call>> host(
    WidgetTester tester, {
    CutoffBudget? budget,
    Size size = const Size(390, 844),
    bool settle = true,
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
          key: UniqueKey(),
          onFinish: ({payday, budget}) =>
              calls.add((payday: payday, budget: budget)),
          initialBudget: budget,
          now: DateTime(2026, 11, 7),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
    }
    return calls;
  }

  String typed(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  int shown(WidgetTester tester) =>
      tester.widget<RollingAmount>(find.byType(RollingAmount)).value;

  /// Drags the ruler [dx] and lets go without a flick.
  Future<void> drag(WidgetTester tester, double dx) async {
    final g = await tester.startGesture(tester.getCenter(ruler));
    // Past the slop first, which a drag does not count.
    await g.moveBy(Offset(20 * dx.sign, 0));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(dx / 10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await g.moveBy(Offset.zero, timeStamp: const Duration(seconds: 2));
    await g.up(timeStamp: const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
  }

  testWidgets('it starts at nothing and passes nothing', (tester) async {
    final calls = await host(tester);
    expect(typed(tester), '');
    expect(shown(tester), 0);
    expect(
      find.text('Drag the ruler, or tap the amount to type.'),
      findsOneWidget,
    );
    await finish(tester);
    expect(calls, [nothing]);
  });

  testWidgets('dragging sets an amount in steps of 500', (tester) async {
    final calls = await host(tester);
    // Twenty ticks of 11 pixels.
    await drag(tester, -220);
    final amount = int.parse(typed(tester));
    expect(amount % 500, 0);
    expect(amount, inInclusiveRange(9000, 12000));
    expect(shown(tester), amount);
    expect(find.textContaining('a day over this 16-day'), findsOneWidget);
    expect(find.text('Budget until payday'), findsOneWidget);
    await finish(tester);
    expect(calls, [(payday: null, budget: amount * 100)]);
  });

  testWidgets('the very first step shows at once', (tester) async {
    await host(tester);
    final g = await tester.startGesture(tester.getCenter(ruler));
    await g.moveBy(const Offset(-20, 0));
    while (typed(tester).isEmpty) {
      await g.moveBy(const Offset(-2, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(typed(tester), '500');
    expect(shown(tester), 500);
    expect(find.textContaining('₱31'), findsOneWidget);
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a ruler that was only played with is skipped', (tester) async {
    for (final budget in [null, const CutoffBudget(800000, 'PHP')]) {
      final calls = await host(tester, budget: budget);
      await drag(tester, -110);
      expect(typed(tester), isNotEmpty);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(calls, [nothing]);
    }
  });

  testWidgets('dragging back to zero is no budget', (tester) async {
    final calls = await host(tester);
    await drag(tester, -110);
    expect(typed(tester), isNotEmpty);
    // Past the end; it springs back to it and stays on the page.
    await drag(tester, 330);
    expect(typed(tester), '');
    expect(find.text('Budget until payday'), findsOneWidget);
    await finish(tester);
    expect(calls, [nothing]);
  });

  testWidgets('a flick glides on and stops on a step', (tester) async {
    await host(tester);
    await tester.fling(ruler, const Offset(-120, 0), 900);
    await tester.pump();
    final early = shown(tester);
    await tester.pumpAndSettle();
    expect(int.parse(typed(tester)) % 500, 0);
    expect(shown(tester), greaterThan(early));

    // As hard as it goes, it ends where the ruler does.
    for (var i = 0; i < 8; i++) {
      await tester.fling(ruler, const Offset(-150, 0), 6000);
      await tester.pumpAndSettle();
    }
    expect(typed(tester), '100000');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a budget between two ticks stays until it is dragged', (
    tester,
  ) async {
    const budget = CutoffBudget(1234600, 'PHP');
    var calls = await host(tester, budget: budget);
    expect(typed(tester), '12346');
    expect(shown(tester), 12346);
    await finish(tester);
    expect(calls, [nothing]);

    calls = await host(tester, budget: budget);
    await drag(tester, -44);
    final amount = int.parse(typed(tester));
    expect(amount % 500, 0);
    expect(amount, greaterThan(12500));
    await finish(tester);
    expect(calls, [(payday: null, budget: amount * 100)]);
  });

  testWidgets('typing is kept as typed, and the ruler goes on from it', (
    tester,
  ) async {
    await host(tester);
    await tester.tap(find.byType(RollingAmount));
    await tester.pumpAndSettle();
    expect(find.byType(RollingAmount), findsNothing);
    await tester.enterText(find.byType(TextField), '20123.5');
    await tester.pumpAndSettle();
    expect(typed(tester), '20123.5');
    await drag(tester, -22);
    expect(int.parse(typed(tester)), inInclusiveRange(20500, 22000));
    // Dragging puts the keyboard away.
    expect(find.byType(RollingAmount), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('an amount past the end stretches the ruler', (tester) async {
    await host(tester);
    await tester.enterText(find.byType(TextField), '250000');
    await tester.pumpAndSettle();
    await drag(tester, 22);
    expect(int.parse(typed(tester)), inInclusiveRange(248000, 249500));
    await tester.enterText(find.byType(TextField), '99999999999');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging clears a refused 0, and Enter still finishes', (
    tester,
  ) async {
    final calls = await host(tester);
    await tester.enterText(find.byType(TextField), '0');
    await finish(tester);
    expect(find.text('Enter an amount, like 10000.'), findsOneWidget);
    await drag(tester, -110);
    expect(find.text('Enter an amount, like 10000.'), findsNothing);
    final amount = int.parse(typed(tester));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, [(payday: null, budget: amount * 100)]);
  });

  testWidgets('other currencies step in amounts that suit them', (
    tester,
  ) async {
    await host(tester, budget: const CutoffBudget(50000, 'USD'));
    expect(shown(tester), 500);
    await drag(tester, -22);
    expect(int.parse(typed(tester)), inInclusiveRange(525, 625));
    expect(int.parse(typed(tester)) % 25, 0);

    // Yen have no cents.
    final calls = await host(tester, budget: const CutoffBudget(30000, 'JPY'));
    expect(shown(tester), 30000);
    await drag(tester, -22);
    final yen = int.parse(typed(tester));
    expect(yen % 1000, 0);
    await finish(tester);
    expect(calls, [(payday: null, budget: yen)]);
  });

  testWidgets('a screen reader steps it like any slider', (tester) async {
    final handle = tester.ensureSemantics();
    await host(tester);
    final node = tester.getSemantics(ruler);
    expect(node.value, 'No budget');
    expect(node.increasedValue, '₱500');
    for (var i = 0; i < 3; i++) {
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.increase,
          nodeId: node.id,
          viewId: tester.view.viewId,
        ),
      );
      await tester.pumpAndSettle();
    }
    expect(typed(tester), '1500');
    expect(tester.getSemantics(ruler).value, '₱1,500');
    expect(find.bySemanticsLabel('Budget amount'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('it can be dragged while the dot is still coming in', (
    tester,
  ) async {
    await host(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 700));
    await drag(tester, -110);
    expect(int.parse(typed(tester)), greaterThan(3000));
    expect(tester.takeException(), isNull);
  });

  testWidgets('coming back keeps the amount', (tester) async {
    await host(tester);
    await drag(tester, -110);
    final amount = typed(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BudgetDial), findsNothing);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(typed(tester), amount);
    expect(shown(tester), int.parse(amount));
  });

  testWidgets('with reduced motion it moves without gliding', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await host(tester);
    await tester.fling(ruler, const Offset(-120, 0), 900);
    await tester.pump();
    final amount = typed(tester);
    expect(int.parse(amount) % 500, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(typed(tester), amount);
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long amount fits a small phone at large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await host(tester, size: const Size(360, 640));
    await tester.enterText(find.byType(TextField), '1234567890');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await drag(tester, 22);
    expect(tester.takeException(), isNull);
    // The test font is wider than the app's, so here it takes a scroll.
    await tester.ensureVisible(ruler);
    await tester.pumpAndSettle();
    expect(ruler.hitTestable(), findsOneWidget);
    expect(find.text('Get started').hitTestable(), findsOneWidget);
  });
}
