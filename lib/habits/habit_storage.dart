import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'habit_book.dart';

/// Saved habit data exists but can't be decoded. Kept apart from "nothing
/// saved yet" so a bad read never gets overwritten with an empty book.
class HabitStorageException implements Exception {
  final Object cause;
  const HabitStorageException(this.cause);
  @override
  String toString() => 'Habit data could not be read: $cause';
}

/// The habit book as one JSON value in shared preferences, next to Typed's
/// notes (local-first, no account). Writes are queued so a quick run of
/// taps lands in order.
class HabitStorage {
  static const key = 'habits_v1';

  Future<void> _tail = Future.value();

  /// The saved book, an empty one when nothing is saved yet. Throws
  /// [HabitStorageException] when the saved data is corrupt.
  Future<HabitBook> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return HabitBook();
    try {
      return HabitBook.fromJson(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
    } catch (e) {
      throw HabitStorageException(e);
    }
  }

  Future<void> save(HabitBook book) {
    final raw = jsonEncode(book.toJson());
    final next = _tail.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, raw);
    });
    _tail = next.catchError((_) {});
    return next;
  }
}
