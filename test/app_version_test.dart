import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:typed/utils/app_version.dart';

void main() {
  test('the app knows its own version', () {
    final line = File(
      'pubspec.yaml',
    ).readAsLinesSync().singleWhere((l) => l.startsWith('version:'));

    expect(
      line.trim(),
      'version: $kAppVersion+$kAppBuild',
      reason:
          'Change lib/utils/app_version.dart with pubspec.yaml, and add the '
          'release to release_notes.dart',
    );
  });
}
