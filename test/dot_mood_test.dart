import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/screens/onboarding_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/intro_sound.dart';
import 'package:typed/widgets/the_dot.dart';

/// How the dot feels, and what is heard of it.
void main() {
  late List<String> heard;

  setUp(() {
    heard = [];
    IntroSound.listener = (name, volume, rate) => heard.add(name);
  });
  tearDown(() => IntroSound.listener = null);

  Future<void> alone(WidgetTester tester, {DotCue? cue}) async {
    IntroSound.on = true;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DotActor(
          start: (_) => const DotSpot(Offset(400, 300), 22),
          beats: const [],
          color: const Color(0xFF5B57D6),
          cue: cue,
          onSkip: () {},
        ),
      ),
    );
  }

  DotMood mood(WidgetTester tester) =>
      tester.state<DotActorState>(find.byType(DotActor).last).mood;

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> intro(WidgetTester tester) async {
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
          key: UniqueKey(),
          onFinish: ({payday, budget}) {},
          now: DateTime(2026, 11, 7, 18),
        ),
      ),
    );
  }

  testWidgets('a poke makes it happy, four in a row dizzy', (tester) async {
    await alone(tester);
    expect(mood(tester), DotMood.calm);
    await tester.tapAt(const Offset(405, 295));
    await run(tester, 100);
    expect(mood(tester), DotMood.happy);
    expect(heard, ['pop-2']);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(const Offset(405, 295));
      await run(tester, 100);
    }
    expect(mood(tester), DotMood.dizzy);
    await tester.pumpAndSettle();
    expect(mood(tester), DotMood.calm);
  });

  testWidgets('a touch beside it, or a drag across it, is no poke', (
    tester,
  ) async {
    await alone(tester);
    await tester.tapAt(const Offset(480, 300));
    await run(tester, 100);
    expect(mood(tester), DotMood.calm);
    await tester.dragFrom(const Offset(400, 300), const Offset(90, 0));
    await run(tester, 100);
    expect(mood(tester), DotMood.calm);
    expect(heard, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('left alone it falls asleep, and a touch wakes it', (
    tester,
  ) async {
    await alone(tester);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(mood(tester), DotMood.calm);
    await tester.pump(const Duration(seconds: 12));
    await tester.pumpAndSettle();
    expect(mood(tester), DotMood.asleep);
    // Asleep, nothing moves at all.
    expect(tester.hasRunningAnimations, isFalse);
    await tester.tapAt(const Offset(100, 100));
    await tester.pump(const Duration(milliseconds: 16));
    expect(mood(tester), DotMood.wide);
    await tester.pumpAndSettle();
    expect(mood(tester), DotMood.calm);
  });

  testWidgets('every sound it asks the phone to load is in the app', (
    tester,
  ) async {
    const channel = MethodChannel('com.z4yed.typed/sound');
    var names = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'open') names = (call.arguments as List).cast();
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    IntroSound.open();
    await tester.pump();
    expect(names, hasLength(4));
    await tester.runAsync(() async {
      for (final name in names) {
        final file = await rootBundle.load('assets/sounds/$name.wav');
        expect(file.lengthInBytes, greaterThan(1000), reason: name);
      }
    });
  });

  testWidgets('with reduced motion it neither reacts nor sounds', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await intro(tester);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Turn sound off'), findsNothing);
    await tester.tapAt(tester.getCenter(find.text('Typed')));
    await tester.pump(const Duration(seconds: 20));
    expect(mood(tester), DotMood.calm);
    expect(tester.hasRunningAnimations, isFalse);
    expect(heard, isEmpty);
  });

  testWidgets('the first page is heard once, and can be turned off', (
    tester,
  ) async {
    await intro(tester);
    await tester.pumpAndSettle();
    expect(heard.first, 'tap');
    expect(heard, contains('pop-1'));

    await tester.tap(find.byTooltip('Turn sound off'));
    await tester.pumpAndSettle();
    heard.clear();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('When’s payday?'), findsOneWidget);
    expect(heard, isEmpty);
    expect(find.byTooltip('Turn sound on'), findsOneWidget);
  });

  testWidgets('nothing is heard over a screen reader', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await intro(tester);
    await tester.pumpAndSettle();
    expect(heard, isEmpty);
    expect(find.byTooltip('Turn sound off'), findsNothing);
  });

  testWidgets('the ruler: strain at either end, dizzy after a hard flick', (
    tester,
  ) async {
    await intro(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    final ruler = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == 'Budget ruler',
    );

    Future<void> pull(double dx) async {
      final g = await tester.startGesture(tester.getCenter(ruler));
      await g.moveBy(Offset(20 * dx.sign, 0));
      await g.moveBy(Offset(dx, 0));
      await run(tester, 100);
      expect(mood(tester), DotMood.strain);
      await g.up();
      await tester.pumpAndSettle();
      expect(mood(tester), DotMood.calm);
    }

    // Past nothing, and past the most there is: the same face.
    await pull(120);
    for (var i = 0; i < 6; i++) {
      await tester.fling(ruler, const Offset(-150, 0), 6000);
      await tester.pumpAndSettle();
    }
    await pull(-120);

    final faces = <DotMood>{};
    await tester.fling(ruler, const Offset(150, 0), 1200);
    for (var t = 0; t < 4000; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      faces.add(mood(tester));
    }
    expect(faces, containsAll([DotMood.wide, DotMood.dizzy]));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
