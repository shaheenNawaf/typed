import 'dart:async';

import 'package:typed/screens/home_screen.dart';

/// Home offers no release notes unless a test asks for them: without a
/// last-seen build, every Home test would gain an update row.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  HomeScreen.appBuild = () => 0;
  await testMain();
}
