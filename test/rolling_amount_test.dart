import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/widgets/rolling_amount.dart';

/// The budget page's big number: an odometer that only shows real amounts.
void main() {
  Future<void> show(
    WidgetTester tester,
    int value, {
    int step = 500,
    bool still = false,
  }) => tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RollingAmount(
            value: value,
            step: step,
            symbol: '₱',
            fontSize: 56,
            color: const Color(0xFF000000),
            zeroColor: const Color(0xFF888888),
            symbolColor: const Color(0xFF888888),
          ),
        ),
      ),
    ),
  );

  RollingAmountState state(WidgetTester tester) =>
      tester.state<RollingAmountState>(find.byType(RollingAmount));

  /// Every amount it passed, in order, until it stood still.
  Future<List<int>> passed(WidgetTester tester) async {
    final seen = <int>[];
    while (tester.hasRunningAnimations) {
      await tester.pump(const Duration(milliseconds: 16));
      final (low, high, part) = state(tester).roll;
      expect(part, inInclusiveRange(0, 1));
      for (final v in [low, high]) {
        if (!seen.contains(v)) seen.add(v);
      }
    }
    return seen;
  }

  testWidgets('it only rolls between amounts that exist', (tester) async {
    await show(tester, 9500);
    await show(tester, 21000);
    final up = await passed(tester);
    expect(up, contains(21000));
    expect(up.every((v) => v % 500 == 0), isTrue, reason: '$up');

    await show(tester, 0);
    final down = await passed(tester);
    expect(down.every((v) => v % 500 == 0 && v >= 0), isTrue, reason: '$down');
    expect(state(tester).roll.$1, 0);
  });

  testWidgets('it turns the way the amount goes', (tester) async {
    await show(tester, 12000);
    for (final to in [9500, 14000, 500]) {
      final from = state(tester).widget.value;
      await show(tester, to);
      var last = from.toDouble();
      while (tester.hasRunningAnimations) {
        await tester.pump(const Duration(milliseconds: 16));
        final (low, high, part) = state(tester).roll;
        final at = low + (high - low) * part;
        // The spring's own last nudge aside.
        final way = to > from ? at - last : last - at;
        expect(way, greaterThan(-(to - from).abs() * 0.02), reason: '$at');
        last = at;
      }
      expect(state(tester).roll.$1, to);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a typed amount between two steps is passed as it is', (
    tester,
  ) async {
    await show(tester, 12346);
    expect(state(tester).roll.$1, 12346);
    await show(tester, 13000);
    final seen = await passed(tester);
    expect(seen.take(2), [12346, 12500]);
    // The spring goes past by a hair.
    expect(seen.where((v) => v % 500 != 0), [12346]);
    await show(tester, 1234);
    expect(await passed(tester), contains(1234));
    expect(state(tester).roll.$1, 1234);
  });

  testWidgets('it stands still once it is there, or with reduced motion', (
    tester,
  ) async {
    await show(tester, 500);
    expect(tester.hasRunningAnimations, isFalse);
    await show(tester, 1000);
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    await show(tester, 90000, still: true);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(state(tester).roll.$1, 90000);
  });
}
