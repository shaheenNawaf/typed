import '../models/note.dart';

/// True for the two note types that hold money entries.
///
/// `Note.type` has no single 'finance' value: a finance note is typed
/// `'expense'` or `'income'`, which also seeds the default direction of its
/// add form. Per-entry `MoneyEntry.type` overrides the note when present.
///
/// This is the ONLY place that predicate may live. The loose
/// `type != 'text'` check it replaces also matched `'todo'`, so a task note
/// carrying amounts leaked into finance totals, the CSV export, the finance
/// widget and budget alerts.
bool isFinanceType(String? type) =>
    type == 'expense' || type == 'income';

/// Money moved between the user's own places (a withdrawal, a deposit). Only
/// an entry has this type, never a note. It is listed with the others but is
/// neither spent nor earned, so no total, budget or per-day figure counts it.
const kTransfer = 'transfer';

/// The sign in front of an entry's amount: a transfer has none.
String moneySign(String? type) => switch (type) {
  'income' => '+',
  kTransfer => '',
  _ => '\u2212',
};

/// What tapping an entry's icon turns it into, before it is saved.
String nextMoneyType(String type) => switch (type) {
  'expense' => 'income',
  'income' => kTransfer,
  _ => 'expense',
};

/// True when [n] is a finance note, ignoring archive/trash state.
bool isFinanceNote(Note n) => isFinanceType(n.type);

/// True when [n] is a finance note that should count toward totals: not
/// archived and not in the trash. This is the predicate every aggregation
/// site must use.
bool isVisibleFinanceNote(Note n) =>
    isFinanceNote(n) && !n.isArchived && !n.isDeleted;