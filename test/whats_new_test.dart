import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/release_notes.dart';
import 'package:typed/widgets/whats_new.dart';

void main() {
  const voiceRow = 'A better voice model is ready';

  Future<void> host(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
        ),
        home: home,
      ),
    );
  }

  Widget rowScreen({VoidCallback? onOpen, VoidCallback? onDismiss}) => Scaffold(
    body: Center(
      child: HomeUpdateRow(
        version: '0.3.5',
        onOpen: onOpen ?? () {},
        onDismiss: onDismiss ?? () {},
      ),
    ),
  );

  Future<void> openSheet(
    WidgetTester tester, {
    required List<Release> releases,
    List<Release> earlier = const [],
    Future<bool> Function()? hasVoiceUpdate,
    VoidCallback? onVoiceModel,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    await host(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showWhatsNewSheet(
              context,
              releases: releases,
              earlier: earlier,
              hasVoiceUpdate: hasVoiceUpdate,
              onVoiceModel: onVoiceModel,
            ),
            child: const Text('open'),
          ),
        ),
      ),
      size: size,
      textScale: textScale,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the row opens and dismisses', (tester) async {
    var opened = 0;
    var dismissed = 0;
    await host(
      tester,
      rowScreen(onOpen: () => opened++, onDismiss: () => dismissed++),
    );

    await tester.tap(find.text('See what’s new'));
    await tester.pumpAndSettle();
    expect((opened, dismissed), (1, 0));

    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pumpAndSettle();
    expect((opened, dismissed), (1, 1));

    final size = tester.getSize(find.byType(IconButton));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
  });

  testWidgets('the row is one button to a screen reader', (tester) async {
    const label = 'Updated to 0.3.5. See what’s new';
    final semantics = tester.ensureSemantics();
    var opened = 0;
    await host(tester, rowScreen(onOpen: () => opened++));

    expect(find.bySemanticsLabel(label), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      containsSemantics(label: label, isButton: true, hasTapAction: true),
    );
    // The two texts are not read again on their own.
    expect(find.bySemanticsLabel('See what’s new'), findsNothing);

    tester.semantics.tap(find.semantics.byLabel(label));
    await tester.pump();
    expect(opened, 1);
    semantics.dispose();
  });

  testWidgets('the row wraps on a narrow phone at large text', (tester) async {
    await host(tester, rowScreen(), size: const Size(320, 640), textScale: 1.3);

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('See what’s new')).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.text('Updated to 0.3.5')).dy,
      ),
    );
  });

  testWidgets('the sheet lists the new releases and hides the rest', (
    tester,
  ) async {
    final all = releasesUpTo(14);
    await openSheet(tester, releases: [all[0]], earlier: [all[1]]);

    expect(find.text('What’s new'), findsOneWidget);
    expect(find.text('Typed 0.3.5'), findsOneWidget);
    for (final item in all[0].items) {
      expect(find.text(item.title), findsOneWidget);
      expect(find.text(item.body), findsOneWidget);
      if (item.moved != null) expect(find.text(item.moved!), findsOneWidget);
    }
    expect(find.text('Typed 0.3.4'), findsNothing);
    expect(find.text('Up next'), findsNothing);

    await tester.ensureVisible(find.text('Earlier updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Earlier updates'));
    await tester.pumpAndSettle();
    expect(find.text('Typed 0.3.4'), findsOneWidget);
    expect(find.text('Up next'), findsOneWidget);

    await tester.ensureVisible(find.text('Earlier updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Earlier updates'));
    await tester.pumpAndSettle();
    expect(find.text('Up next'), findsNothing);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('What’s new'), findsNothing);
  });

  testWidgets('no earlier updates, no expander', (tester) async {
    await openSheet(tester, releases: [releasesUpTo(14).first]);

    expect(find.text('Typed 0.3.5'), findsOneWidget);
    expect(find.text('Earlier updates'), findsNothing);
  });

  group('a voice update is offered only when there is one', () {
    testWidgets('one is ready: the row closes the sheet and calls back', (
      tester,
    ) async {
      var asked = 0;
      var opened = 0;
      final all = releasesUpTo(14);
      await openSheet(
        tester,
        releases: [all[0]],
        earlier: [all[1]],
        hasVoiceUpdate: () async {
          asked++;
          return true;
        },
        onVoiceModel: () => opened++,
      );

      // Rebuilding the sheet does not ask again.
      await tester.ensureVisible(find.text('Earlier updates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Earlier updates'));
      await tester.pumpAndSettle();
      expect(asked, 1);

      await tester.ensureVisible(find.text(voiceRow));
      await tester.pumpAndSettle();
      await tester.tap(find.text(voiceRow));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(find.text('What’s new'), findsNothing);
    });

    testWidgets('none is ready: no row', (tester) async {
      await openSheet(
        tester,
        releases: [releasesUpTo(14).first],
        hasVoiceUpdate: () async => false,
        onVoiceModel: () {},
      );

      expect(find.text('Done'), findsOneWidget);
      expect(find.text(voiceRow), findsNothing);
    });

    testWidgets('nothing to call: no row', (tester) async {
      await openSheet(
        tester,
        releases: [releasesUpTo(14).first],
        hasVoiceUpdate: () async => true,
      );

      expect(find.text('Done'), findsOneWidget);
      expect(find.text(voiceRow), findsNothing);
    });
  });

  testWidgets('a failed voice check shows nothing', (tester) async {
    await openSheet(
      tester,
      releases: [releasesUpTo(14).first],
      hasVoiceUpdate: () async => throw Exception(),
      onVoiceModel: () {},
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text(voiceRow), findsNothing);
  });

  testWidgets('the sheet scrolls on a small phone at large text', (
    tester,
  ) async {
    await openSheet(
      tester,
      releases: [kReleases.first],
      earlier: kReleases.sublist(1),
      hasVoiceUpdate: () async => true,
      onVoiceModel: () {},
      size: const Size(360, 640),
      textScale: 1.3,
    );

    await tester.ensureVisible(find.text('Earlier updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Earlier updates'));
    await tester.pumpAndSettle();

    final last = find.text(kReleases.last.items.last.title);
    expect(last.hitTestable(), findsNothing);
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();

    expect(last.hitTestable(), findsOneWidget);
    expect(find.text('Done').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
