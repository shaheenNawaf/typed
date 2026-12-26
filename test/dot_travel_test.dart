import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/screens/onboarding_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/widgets/budget_dial.dart';
import 'package:typed/widgets/payday_walk.dart';
import 'package:typed/widgets/the_dot.dart';
import 'package:typed/widgets/voice_memo_sheet.dart';

/// One dot for the whole introduction: it crosses from page to page while
/// the pages themselves stay where they are.
void main() {
  Future<void> host(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
        ),
        home: OnboardingScreen(
          onFinish: ({payday, budget}) {},
          now: DateTime(2026, 11, 7, 18),
        ),
      ),
    );
  }

  /// The dots there are to see, without the drops of the first page.
  List<DotActorState> dots(WidgetTester tester) => [
    for (final d in tester.stateList<DotActorState>(find.byType(DotActor)))
      if (d.widget.eyes && d.has && d.spot.r > 0) d,
  ];

  Offset where(DotActorState d) =>
      (d.context.findRenderObject()! as RenderBox).localToGlobal(d.spot.at);

  Future<void> run(WidgetTester tester, int ms, [void Function()? each]) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      each?.call();
    }
  }

  testWidgets('there is one dot at every moment, and it never jumps', (
    tester,
  ) async {
    await host(tester);
    await tester.pumpAndSettle();
    var at = where(dots(tester).single);
    void check() {
      final dot = dots(tester);
      expect(dot, hasLength(1));
      final now = where(dot.single);
      expect((now - at).distance, lessThan(60));
      at = now;
    }

    // On, on again before it is done, and all the way back.
    await tester.tap(find.text('Next'));
    await run(tester, 900, check);
    await tester.tap(find.text('Next'));
    await run(tester, 1200, check);
    for (var i = 0; i < 2; i++) {
      await tester.binding.handlePopRoute();
      await run(tester, 900, check);
    }
    expect(find.text('Typed'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page stays where it is while it fades', (tester) async {
    await host(tester);
    await tester.pumpAndSettle();
    final title = find.text('Typed');
    final at = tester.getTopLeft(title);
    double seen() => tester
        .widget<Opacity>(
          find.ancestor(of: title, matching: find.byType(Opacity)).first,
        )
        .opacity;
    expect(seen(), 1);
    await tester.tap(find.text('Next'));
    var last = 1.0;
    await tester.pump();
    await run(tester, 200, () {
      expect(tester.getTopLeft(title).dx, closeTo(at.dx, 0.01));
      expect(seen(), lessThanOrEqualTo(last));
      last = seen();
    });
    expect(last, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('a peek at the next page and back plays nothing', (tester) async {
    await host(tester);
    await tester.pumpAndSettle();
    final home = where(dots(tester).single);
    final g = await tester.startGesture(const Offset(300, 600));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(-14, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(PaydayWalk), findsOneWidget);
    expect((where(dots(tester).single) - home).distance, lessThan(1));
    // Held still first, so letting go is no flick.
    await tester.pump(const Duration(milliseconds: 300));
    await g.moveBy(Offset.zero, timeStamp: const Duration(seconds: 2));
    await g.up(timeStamp: const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(PaydayWalk), findsNothing);

    // It is still to be walked.
    await tester.tap(find.text('Next'));
    await tester.pump();
    await run(tester, 900);
    final walk = tester.state<PaydayWalkState>(find.byType(PaydayWalk));
    expect(walk.arrived, isFalse);
    await tester.pumpAndSettle();
    expect(walk.arrived, isTrue);
  });

  testWidgets('over the middle and back in one swipe: it comes home', (
    tester,
  ) async {
    await host(tester);
    await run(tester, 2600);
    final g = await tester.startGesture(const Offset(350, 600));
    Future<void> move(double dx) async {
      for (var i = 0; i < 10; i++) {
        await g.moveBy(Offset(dx / 10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await run(tester, 200);
    }

    await move(-280);
    expect(dots(tester), hasLength(1));
    await move(260);
    await g.moveBy(Offset.zero, timeStamp: const Duration(seconds: 3));
    await g.up(timeStamp: const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Typed'), findsOneWidget);
    expect(find.byType(PaydayWalk), findsNothing);
    final p = tester.widget<CaptureExample>(find.byType(CaptureExample));
    expect(p.progress!.typed, CaptureExample.line.length);
    expect(p.progress!.money, isTrue);
    final dot = dots(tester).single;
    expect(dot.spot.r, closeTo(9.5, 0.1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('caught halfway and taken back, Next still works', (
    tester,
  ) async {
    await host(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    final g = await tester.startGesture(const Offset(100, 600));
    await tester.pump(const Duration(milliseconds: 16));
    await g.moveBy(const Offset(40, 0));
    await g.moveBy(const Offset(200, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await g.moveBy(Offset.zero, timeStamp: const Duration(seconds: 2));
    await g.up(timeStamp: const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Typed'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('When’s payday?'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 2 of 3'), findsOneWidget);
  });

  testWidgets('left halfway, it goes on from there', (tester) async {
    await host(tester);
    await run(tester, 3300);
    int typed() => tester
        .widget<CaptureExample>(find.byType(CaptureExample))
        .progress!
        .typed;
    final before = typed();
    expect(before, inExclusiveRange(0, CaptureExample.line.length - 4));
    await tester.pump(const Duration(minutes: 3));
    await tester.pump(const Duration(milliseconds: 16));
    expect(typed(), inInclusiveRange(before, before + 2));
    await tester.pumpAndSettle();
    expect(typed(), CaptureExample.line.length);
  });

  testWidgets('it leans with the ruler, and hangs straight again', (
    tester,
  ) async {
    await host(tester);
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.byType(BudgetDial), findsOneWidget);
    final ruler = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == 'Budget ruler',
    );
    for (final way in [-1, 1]) {
      final g = await tester.startGesture(tester.getCenter(ruler));
      await g.moveBy(Offset(20.0 * way, 0));
      for (var i = 0; i < 14; i++) {
        await g.moveBy(Offset(8.0 * way, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // More money is to the right, and so is its head.
      final lean = dots(tester).single.lean;
      expect(lean * -way, inExclusiveRange(0.2, 0.45));
      await g.up();
      await tester.pumpAndSettle();
      expect(dots(tester).single.lean.abs(), lessThan(0.01));
    }
  });
}
