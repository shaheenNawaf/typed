import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../home/today_plan.dart';
import '../models/budget.dart';
import '../models/money_entry.dart';
import '../models/note.dart';
import 'category_icon.dart';
import 'cutoff.dart';
import 'date_format.dart';
import 'finance_utils.dart';
import 'markdown_display.dart';
import 'note_kind.dart';
import 'streak.dart';

/// Truncates without splitting a UTF-16 surrogate pair (emoji in note
/// previews would otherwise render as a broken tail char in the widget).
String truncateSafe(String value, int max) {
  if (value.length <= max) return value;
  var cut = max;
  final tail = value.codeUnitAt(cut - 1);
  if (tail >= 0xD800 && tail <= 0xDBFF) cut--;
  return '${value.substring(0, cut)}...';
}

/// Days since 1970-01-01 of [when]'s LOCAL calendar date — DST-proof, and
/// computed identically by the Android widgets (see StreakWidget.kt).
int localEpochDay(DateTime when) =>
    DateTime.utc(when.year, when.month, when.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Second line of a Recent-widget row. Notes with no prose (a fresh finance
/// note, an empty page) get a meaningful summary instead of a blank line.
String widgetPreview(Note note) {
  final line = firstPreviewLine(note.content);
  if (line.isNotEmpty) return truncateSafe(line, 80);
  if (isFinanceNote(note)) {
    final count = note.amounts.length;
    if (count == 0) return 'No entries yet';
    return '$count ${count == 1 ? 'entry' : 'entries'}';
  }
  return '';
}

/// Thrown when stored data exists but cannot be decoded.
///
/// This is a distinct signal from "no data saved yet", so callers can decide
/// whether to show an error or fall back to onboarding data instead of
/// silently overwriting the user's notes with an empty list.
class NoteStorageException implements Exception {
  final String key;
  final Object cause;

  const NoteStorageException(this.key, this.cause);

  @override
  String toString() => 'NoteStorageException(key: $key, cause: $cause)';
}

/// Result of a load that distinguishes a successful read from a corrupt one.
class NoteStorageResult<T> {
  final List<T> items;
  final Object? error;

  const NoteStorageResult._(this.items, this.error);

  bool get hasError => error != null;

  static NoteStorageResult<T> success<T>(List<T> items) =>
      NoteStorageResult<T>._(items, null);

  static NoteStorageResult<T> failure<T>(Object error) =>
      NoteStorageResult<T>._(const [], error);
}

/// Serializes writes so that overlapping saves cannot leave stale data on disk.
class _WriteQueue {
  Future<void> _tail = Future.value();

  Future<T> run<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }
}

class NoteStorage {
  static const _notesKey = 'notes_v1';
  static const _budgetsKey = 'budgets_v1';
  static const _widgetRecentKey = 'widget_recent_v1';
  static const _widgetTodoKey = 'widget_todo_v1';
  static const _widgetTodayItemsKey = 'widget_today_items_v1';
  static const _widgetTodayMoneyKey = 'widget_today_money_v1';
  static const _widgetMoneyLatestKey = 'widget_money_latest_v1';
  static const _channel = MethodChannel('com.z4yed.typed/widget');

  final _writeQueue = _WriteQueue();

  /// Loads notes with an explicit success/error signal.
  ///
  /// Returns [NoteStorageResult.failure] when saved data is corrupt, instead
  /// of silently returning an empty list.
  Future<NoteStorageResult<Note>> loadResult() =>
      _load(_notesKey, Note.fromJson);

  Future<bool> hasSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_notesKey);
  }

  Future<void> save(List<Note> notes) {
    return _writeQueue.run(() async {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(notes.map((n) => n.toJson()).toList());
      await prefs.setString(_notesKey, raw);
      await _writeWidgetPayload(prefs, notes);
      try {
        await _channel.invokeMethod('refreshWidgets');
      } catch (_) {}
    });
  }

  /// Rewrites only the home-screen widget payloads from [notes] — on launch
  /// and resume, so a new day (streak, finance month) or an app update that
  /// changed the payload shape reaches the widgets without waiting for an edit.
  Future<void> refreshWidgets(List<Note> notes) {
    return _writeQueue.run(() async {
      final prefs = await SharedPreferences.getInstance();
      await _writeWidgetPayload(prefs, notes);
      try {
        await _channel.invokeMethod('refreshWidgets');
      } catch (_) {}
    });
  }

  /// The Today widget's tasks and the Money widget's payday. Dates go
  /// out absolute (local epoch days), and tomorrow's tasks ride along, so
  /// the widget sorts out what is overdue or due after midnight on its own.
  Future<void> _writeTodayPayload(
    SharedPreferences prefs,
    List<Note> notes,
    DateTime now,
  ) async {
    final plan = buildTodayPlan(notes, now);
    Map<String, dynamic> row(TodayItem i) {
      final w = i.when;
      return {
        'id': i.note.id,
        // Matched against the note line when ticked (as the To-do widget's).
        'text': stripInlineMarkdown(i.raw),
        'title': i.text,
        'done': false,
        'day': w == null ? -1 : localEpochDay(w.day),
        if (w?.hour != null) 'hour': w!.hour,
        if (w?.hour != null) 'minute': w!.minute ?? 0,
        if (w?.partOfDay != null) 'part': w!.partOfDay,
      };
    }

    await prefs.setString(
      _widgetTodayItemsKey,
      jsonEncode([
        for (final i in [
          ...plan.overdue,
          ...plan.dueToday,
          ...plan.tomorrow,
          ...plan.undated.take(3),
        ])
          row(i),
      ]),
    );

    var payday = PaydaySettings.standard;
    CutoffBudget? budget;
    try {
      final pay = prefs.getString(PaydaySettings.prefsKey);
      if (pay != null) {
        payday = PaydaySettings.fromJson(jsonDecode(pay) as Map<String, dynamic>);
      }
      final b = prefs.getString(CutoffBudget.prefsKey);
      if (b != null) {
        budget = CutoffBudget.fromJson(jsonDecode(b) as Map<String, dynamic>);
      }
    } catch (_) {}
    final cutoff = cutoffFor(payday, now);
    final money = cutoffMoney(notes, cutoff, budget, now);
    await prefs.setString(
      _widgetTodayMoneyKey,
      !money.anyLogged && budget == null
          ? '{}'
          : jsonEncode({
              'symbol': currencySymbol(money.currency),
              'decimals': currencyDecimals(money.currency),
              'budget': budget?.amount ?? -1,
              'spent': money.spent,
              'next': localEpochDay(cutoff.nextPayday),
            }),
    );
    await prefs.setString(
      _widgetMoneyLatestKey,
      jsonEncode(_latestExpenses(notes, money.currency, now)),
    );
  }

  /// The newest expenses for the taller Money widget, in the currency its
  /// amount is in.
  List<Map<String, dynamic>> _latestExpenses(
    List<Note> notes,
    String currency,
    DateTime now,
  ) {
    final today = localEpochDay(now);
    final all = [
      for (final n in notes)
        if (isVisibleFinanceNote(n))
          for (final e in n.amounts)
            if (!e.isDemo &&
                (e.type ?? n.type) == 'expense' &&
                (e.currency ?? n.currency ?? 'PHP') == currency &&
                localEpochDay(e.date) <= today)
              e,
    ];
    // Same day: the one added last comes first.
    final order = [for (var i = 0; i < all.length; i++) i]
      ..sort((a, b) {
        final byDay = localEpochDay(all[b].date) - localEpochDay(all[a].date);
        return byDay != 0 ? byDay : b - a;
      });
    return [
      for (final i in order.take(8))
        {
          'name': all[i].category,
          'glyph': categoryIcon(all[i].category).codePoint,
          'day': localEpochDay(all[i].date),
          'text': formatMinorAmount(all[i].amount, currency)
              .replaceFirst(RegExp(r'\.00$'), ''),
        },
    ];
  }

  Future<void> _writeWidgetPayload(
    SharedPreferences prefs,
    List<Note> notes,
  ) async {
    final visible = notes.where((n) => !n.isArchived && !n.isDeleted).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final recent = visible.take(5).map((n) {
      return <String, dynamic>{
        'id': n.id,
        'title': n.title.isEmpty ? 'Untitled' : n.title,
        'preview': widgetPreview(n),
      };
    }).toList();
    await prefs.setString(_widgetRecentKey, jsonEncode(recent));

    final todo = <Map<String, dynamic>>[];
    for (final n in visible) {
      if (!isTaskNote(n)) continue;
      for (final item in parseChecklist(n.content)) {
        // Empty-text template lines (`- [ ] `) are editing scaffolding, not
        // widget rows — the legacy `.+` regex skipped them, keep that.
        if (item.text.isEmpty) continue;
        todo.add({
          'id': n.id,
          'done': item.done,
          'text': stripInlineMarkdown(item.text),
        });
      }
    }
    await prefs.setString(_widgetTodoKey, jsonEncode(todo));
    await _writeTodayPayload(prefs, notes, DateTime.now());

    final budgets = _budgetsFromPrefs(prefs);
    final now = DateTime.now();
    await prefs.setString(
      'widget_streak_v1',
      jsonEncode({
        ...computeWritingStreak(notes, now: now).toJson(),
        // The widget re-derives the streak once this day is over, so a
        // home screen left alone overnight never claims "you wrote today".
        'asOfDay': localEpochDay(now),
      }),
    );
    await prefs.setString(
      'widget_finance_v1',
      jsonEncode(_financePayload(notes, budgets)),
    );
  }

  List<Budget> _budgetsFromPrefs(SharedPreferences prefs) {
    final raw = prefs.getString(_budgetsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((item) => Budget.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Map<String, dynamic> _financePayload(List<Note> notes, List<Budget> budgets) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month);
    final nextMonth = DateTime(now.year, now.month + 1);
    final entries = <MoneyEntry>[];
    final typeByEntry = <String, String>{};
    for (final note in notes) {
      if (!isVisibleFinanceNote(note)) continue;
      for (final entry in note.amounts) {
        // First-run sample data never reaches the widget (see
        // MoneyEntry.isDemo / Budget.isDemo).
        if (entry.isDemo) continue;
        if (!entry.date.isBefore(monthStart) &&
            entry.date.isBefore(nextMonth)) {
          entries.add(entry);
          typeByEntry[entry.id] = entry.type ?? note.type;
        }
      }
    }

    final currencyCounts = <String, int>{};
    for (final entry in entries) {
      final currency = entry.currency ?? 'PHP';
      currencyCounts[currency] = (currencyCounts[currency] ?? 0) + 1;
    }
    final currency = currencyCounts.entries.fold<String>(
      'PHP',
      (current, entry) =>
          entry.value > (currencyCounts[current] ?? 0) ? entry.key : current,
    );
    var income = 0;
    var expense = 0;
    final categorySpend = <String, int>{};
    for (final entry in entries) {
      if ((entry.currency ?? 'PHP') != currency) continue;
      final type = typeByEntry[entry.id] ?? entry.type;
      if (type == 'income') {
        income += entry.amount;
      } else if (type == 'expense') {
        expense += entry.amount;
        categorySpend[entry.category] =
            (categorySpend[entry.category] ?? 0) + entry.amount;
      }
    }

    Budget? selectedBudget;
    var selectedSpent = 0;
    var selectedRatio = 0.0;
    for (final budget in budgets) {
      if (budget.isDemo ||
          budget.period != 'month' ||
          budget.currency != currency) {
        continue;
      }
      final spent = categorySpend[budget.category] ?? 0;
      final ratio = budget.limit > 0 ? spent / budget.limit : 0.0;
      if (selectedBudget == null || ratio > selectedRatio) {
        selectedBudget = budget;
        selectedSpent = spent;
        selectedRatio = ratio;
      }
    }

    // Amounts are pre-formatted (minor units live exactly once in Dart code);
    // the widget just renders text.
    return {
      'month': '${monthShort(now.month)} ${now.year}',
      // year*12 + zero-based month: the widget compares it to the device
      // clock and shows a fresh-month state instead of last month's totals.
      'monthIndex': now.year * 12 + now.month - 1,
      'currency': currency,
      // Other currencies are never folded into the totals; the widget says
      // which one it is showing when there is more than one.
      'currencyCount': currencyCounts.length,
      'incomeText': formatMinorAmount(income, currency),
      'expenseText': formatMinorAmount(expense, currency),
      'balanceText': formatMinorAmount(income - expense, currency),
      'empty': income == 0 && expense == 0,
      'budgetCategory': selectedBudget?.category ?? '',
      'hasBudget': selectedBudget != null && selectedBudget.limit > 0,
      'budgetPercent': selectedBudget != null && selectedBudget.limit > 0
          ? (selectedSpent / selectedBudget.limit * 100).round().clamp(0, 100)
          : 0,
      'budgetOver': selectedBudget != null && selectedSpent > selectedBudget.limit,
      'budgetSpentText': formatMinorAmount(selectedSpent, currency),
      'budgetLimitText': selectedBudget == null
          ? ''
          : formatMinorAmount(selectedBudget.limit, currency),
    };
  }

  /// Loads budgets with an explicit success/error signal.
  Future<NoteStorageResult<Budget>> loadBudgetsResult() =>
      _load(_budgetsKey, Budget.fromJson);

  Future<NoteStorageResult<T>> _load<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return NoteStorageResult.success<T>([]);
    }
    try {
      final list = jsonDecode(raw) as List;
      final items = list
          .map((e) => fromJson(e as Map<String, dynamic>))
          .toList();
      return NoteStorageResult.success<T>(items);
    } catch (e) {
      return NoteStorageResult.failure<T>(NoteStorageException(key, e));
    }
  }

  Future<void> saveBudgets(List<Budget> budgets) {
    return _writeQueue.run(() async {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(budgets.map((b) => b.toJson()).toList());
      await prefs.setString(_budgetsKey, raw);
      final notesRaw = prefs.getString(_notesKey);
      if (notesRaw != null) {
        try {
          final notes = (jsonDecode(notesRaw) as List)
              .map((item) => Note.fromJson(item as Map<String, dynamic>))
              .toList();
          await prefs.setString(
            'widget_finance_v1',
            jsonEncode(_financePayload(notes, budgets)),
          );
          try {
            await _channel.invokeMethod('refreshWidgets');
          } catch (_) {}
        } catch (_) {}
      }
    });
  }
}
