import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/widgets/land_glow.dart';

void main() {
  tearDown(Landed.clear);

  Widget host(Widget child) => MaterialApp(
        theme: ThemeData(
          extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
        ),
        home: Scaffold(body: child),
      );

  Finder glow() => find.descendant(
        of: find.byType(LandGlow),
        matching: find.byType(DecoratedBox),
      );

  testWidgets('a just-added row glows once, then fades', (tester) async {
    Landed.mark(['Buy eggs']);
    await tester.pumpWidget(
      host(const LandGlow(landedKey: 'buy eggs ', child: Text('Buy eggs'))),
    );
    expect(glow(), findsOneWidget);
    final start = (tester.widget<DecoratedBox>(glow()).decoration
            as BoxDecoration)
        .color!
        .a;
    expect(start, greaterThan(0));

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 2));
    final end = (tester.widget<DecoratedBox>(glow()).decoration
            as BoxDecoration)
        .color!
        .a;
    expect(end, 0);

    // Spent: the same row built again does not glow.
    await tester.pumpWidget(host(const SizedBox()));
    await tester.pumpWidget(
      host(const LandGlow(landedKey: 'Buy eggs', child: Text('Buy eggs'))),
    );
    expect(glow(), findsNothing);
  });

  testWidgets('other rows never glow', (tester) async {
    Landed.mark(['Buy eggs']);
    await tester.pumpWidget(
      host(const LandGlow(landedKey: 'Call the bank', child: Text('x'))),
    );
    expect(glow(), findsNothing);
  });
}
