import '../models/note.dart';
import '../utils/note_kind.dart';

/// One thing spent today, for the row under Home's now line.
class HomeSpent {
  final String id;
  final String label;
  final int minor;

  const HomeSpent({required this.id, required this.label, required this.minor});
}

/// Today's expenses, oldest first, in the currency most was spent in.
/// Sample (demo) entries count too, so a first day can show the row.
({String currency, List<HomeSpent> items}) spentToday(
  List<Note> notes,
  DateTime now,
) {
  final day = DateTime(now.year, now.month, now.day);
  final until = day.add(const Duration(days: 1));
  final by = <String, List<(DateTime, HomeSpent)>>{};
  for (final n in notes) {
    if (!isVisibleFinanceNote(n)) continue;
    for (final e in n.amounts) {
      if ((e.type ?? n.type) != 'expense') continue;
      if (e.date.isBefore(day) || !e.date.isBefore(until)) continue;
      final note = e.note?.trim() ?? '';
      final label = note.isNotEmpty ? note : e.category;
      final cur = e.currency ?? n.currency ?? 'PHP';
      (by[cur] ??= []).add((
        e.date,
        HomeSpent(
          id: e.id,
          label: label.isEmpty
              ? 'Spent'
              : '${label[0].toUpperCase()}${label.substring(1)}',
          minor: e.amount,
        ),
      ));
    }
  }
  if (by.isEmpty) return (currency: 'PHP', items: const []);
  int total(List<(DateTime, HomeSpent)> l) =>
      l.fold(0, (a, b) => a + b.$2.minor);
  final cur = by.keys.reduce((a, b) => total(by[a]!) >= total(by[b]!) ? a : b);
  final list = by[cur]!..sort((a, b) => a.$1.compareTo(b.$1));
  return (currency: cur, items: [for (final x in list) x.$2]);
}
