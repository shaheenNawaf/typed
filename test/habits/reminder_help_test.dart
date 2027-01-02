import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typed/habits/reminder_health.dart';
import 'package:typed/theme/palettes.dart';
import 'package:typed/widgets/reminder_help.dart';

void main() {
  const channel = MethodChannel('com.z4yed.typed/widget');
  late Map<String, Object?> phone;
  late List<MethodCall> calls;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    phone = {
      'missed': true,
      'notifications': true,
      'exact': false,
      'battery': false,
      'autostart': false,
      'brand': 'Samsung',
    };
    calls = [];
  });

  void answer(WidgetTester t) => t.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'reminderHealth' ? phone : null;
      });

  testWidgets('offered once a reminder was held back, until waved off', (
    t,
  ) async {
    answer(t);
    expect(await ReminderHealth.needsHelp(), isTrue);
    await ReminderHealth.hide();
    expect(await ReminderHealth.needsHelp(), isFalse);
  });

  testWidgets('not offered when nothing can be done, or nothing was missed', (
    t,
  ) async {
    answer(t);
    phone['missed'] = false;
    expect(await ReminderHealth.needsHelp(), isFalse);
    phone.addAll({'missed': true, 'exact': true, 'battery': true});
    expect(await ReminderHealth.needsHelp(), isFalse);
  });

  testWidgets('each step opens its setting and is ticked on the way back', (
    t,
  ) async {
    answer(t);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [kPalettes.first.light]),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showReminderHelp(context),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.textContaining('Your Samsung phone held one'), findsOneWidget);
    expect(find.text('Turn on notifications'), findsNothing);
    expect(find.text('Let Typed start by itself'), findsNothing);
    await t.tap(find.text('Let Typed run in the background'));
    expect(calls.last.method, 'openReminderSetting');
    expect(calls.last.arguments, 'battery');

    phone.addAll({'exact': true, 'battery': true});
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(find.textContaining('All set'), findsOneWidget);
  });
}
