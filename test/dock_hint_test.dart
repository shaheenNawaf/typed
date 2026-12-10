import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/models/note.dart';
import 'package:typed/screens/home_screen.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/utils/note_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final ch in ['com.z4yed.typed/widget', 'flutter_timezone']) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
  }

  final today = DateTime.now().millisecondsSinceEpoch ~/ 86400000;

  Future<void> pumpNotes(WidgetTester tester, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues({
      'onboarded_v1': true,
      'onboarding_flow_complete_v1': true,
      'shell_state_v1': '{"filter":"notes","tab":"notes"}',
      ...prefs,
    });
    await NoteStorage().save([
      Note(id: 'a', title: 'A note', content: 'hi', tags: const []),
    ]);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        extensions: <ThemeExtension<dynamic>>[kPalettes.first.light],
      ),
      home: const HomeScreen(),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  testWidgets('the swipe-up tip shows in its first days', (tester) async {
    await pumpNotes(tester, {'dock_swipe_hint_first_v1': today - 1});
    expect(find.text('Swipe up for more'), findsOneWidget);
  });

  testWidgets('the swipe-up tip retires for good after three days',
      (tester) async {
    await pumpNotes(tester, {'dock_swipe_hint_first_v1': today - 3});
    expect(find.text('Swipe up for more'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('dock_swipe_hint_seen_v1'), isTrue);
  });

  testWidgets('a first launch starts the tip clock', (tester) async {
    await pumpNotes(tester, {});
    expect(find.text('Swipe up for more'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('dock_swipe_hint_first_v1'), today);
  });
}
