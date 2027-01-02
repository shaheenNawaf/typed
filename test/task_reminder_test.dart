import 'package:flutter_test/flutter_test.dart';
import 'package:typed/utils/notifications.dart';

void main() {
  test('a task reminder carries its name and the line that finds it', () {
    final at = DateTime(2026, 10, 20, 15);
    final r = NotificationService.nativeTask(
      '**Call** the dentist — Tue, Oct 20, 3 PM',
      'Errands',
      at,
    );
    expect(r['name'], 'Call the dentist');
    expect(r['text'], 'Call the dentist — Tue, Oct 20, 3 PM');
    expect(r['from'], 'From Errands');
    expect(r['ms'], at.millisecondsSinceEpoch);
    expect(
      NotificationService.nativeTask('Buy milk', '', at).containsKey('from'),
      isFalse,
    );
  });
}
