import 'package:flutter/material.dart';

/// One line of a release: what changed, in the user's words.
class ReleaseItem {
  final IconData icon;
  final String title;
  final String body;

  /// Where something went, when it moved.
  final String? moved;

  /// Only true of the Android app: hidden on web and desktop.
  final bool phoneOnly;

  const ReleaseItem(
    this.icon,
    this.title,
    this.body, {
    this.moved,
    this.phoneOnly = false,
  });
}

class Release {
  final int build;
  final String version;
  final List<ReleaseItem> items;

  const Release(this.build, this.version, this.items);
}

/// Newest first.
const List<Release> kReleases = [
  Release(14, '0.3.5', [
    ReleaseItem(
      Icons.short_text_rounded,
      'A task and a spend in one line',
      'Each goes where it belongs. On a phone, tap +, then Task, and type.',
    ),
    ReleaseItem(
      Icons.view_timeline_outlined,
      'Your day in order',
      'Home lists tasks by time, with how long they take, their steps, '
          'and the free hours between.',
    ),
    ReleaseItem(
      Icons.text_format_rounded,
      'Notes without symbols',
      'Bold, headings and lists look like themselves while you write.',
      moved:
          'Formatting is under Aa, below the note. '
          'Preview and the / menu are gone.',
    ),
    ReleaseItem(
      Icons.slideshow_outlined,
      'A shorter introduction',
      'Replay it from Settings to change payday or your budget, '
          'and nothing else changes.',
    ),
  ]),
  Release(13, '0.3.4', [
    ReleaseItem(
      Icons.bolt_rounded,
      'Up next',
      'Home puts your next timed task on its own card, with a countdown.',
    ),
    ReleaseItem(
      Icons.add_rounded,
      'One + for everything',
      'Tap + for Speak, Task, Expense or Note, or hold it to start talking.',
      moved: 'Typing moved from Home to +, then Task.',
      phoneOnly: true,
    ),
    ReleaseItem(
      Icons.swipe_rounded,
      'Swipe tasks',
      'Right finishes a task, left moves it to tomorrow, '
          'and Undo takes it back.',
    ),
  ]),
  Release(12, '0.3.3', [
    ReleaseItem(
      Icons.calendar_today_outlined,
      'Dates in Taglish',
      'Say or type “bukas”, “sa Lunes” or “alas-singko” and the task gets '
          'that day or time.',
    ),
    ReleaseItem(
      Icons.graphic_eq_rounded,
      'A better voice model',
      'An optional download that writes cleaner tasks and titles, '
          'in Settings under Smarter voice memos.',
      phoneOnly: true,
    ),
  ]),
  Release(11, '0.3.2', [
    ReleaseItem(
      Icons.calendar_view_week_outlined,
      'Your week at the top',
      'Home shows seven days with marks for tasks and spending; '
          'tap a day to read it.',
    ),
    ReleaseItem(
      Icons.language_rounded,
      'Voice language',
      'Settings lists the languages this phone can hear on its own.',
      phoneOnly: true,
    ),
    ReleaseItem(
      Icons.add_card_outlined,
      'Log an expense from the app icon',
      'Hold the Typed icon and pick Log expense.',
      phoneOnly: true,
    ),
  ]),
  Release(9, '0.3.0', [
    ReleaseItem(
      Icons.savings_outlined,
      'Money until payday',
      'With a budget set, Home shows what is left and how much that is a day.',
    ),
    ReleaseItem(
      Icons.widgets_outlined,
      'A Today widget',
      'Today’s tasks and your money until payday, on the home screen.',
      phoneOnly: true,
    ),
    ReleaseItem(
      Icons.nights_stay_outlined,
      'Evenings and Mondays',
      'After six, Home looks at tomorrow, and on Mondays it looks back at '
          'last week.',
    ),
  ]),
];

/// The releases this build contains, newest first. Without [phone], only
/// what also holds there; a release with nothing left is left out.
List<Release> releasesUpTo(int build, {bool phone = true}) {
  final out = <Release>[];
  for (final r in kReleases) {
    if (r.build > build) continue;
    final items = [
      for (final i in r.items)
        if (phone || !i.phoneOnly) i,
    ];
    if (items.isNotEmpty) out.add(Release(r.build, r.version, items));
  }
  return out;
}

/// What to show after an update. No record of a last build: the newest only.
List<Release> unseenReleases({
  required int? lastSeen,
  required int build,
  bool phone = true,
}) {
  final all = releasesUpTo(build, phone: phone);
  if (lastSeen == null) return all.take(1).toList();
  return [
    for (final r in all)
      if (r.build > lastSeen) r,
  ];
}
