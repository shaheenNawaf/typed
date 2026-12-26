import 'package:flutter/material.dart';

import 'date_format.dart';

class NoteTemplate {
  final String name;
  final IconData icon;
  final String title;
  final String content;
  final String preview;
  final List<String> tags;
  final String? type;
  final String? currency;

  const NoteTemplate({
    required this.name,
    required this.icon,
    required this.title,
    required this.content,
    required this.preview,
    this.tags = const [],
    this.type,
    this.currency,
  });
}

List<NoteTemplate> getNoteTemplates() {
  final now = DateTime.now();
  // Reads like a date, not a database key ("Oct 16, 2026", not 2026-10-16).
  final today = '${monthShort(now.month)} ${now.day}, ${now.year}';
  return [
    NoteTemplate(
      name: 'Blank note',
      icon: Icons.note_add_outlined,
      title: 'Untitled',
      content: '',
      preview: 'Start with a clean slate.',
    ),
    NoteTemplate(
      name: 'Daily journal',
      icon: Icons.menu_book_outlined,
      title: 'Journal — $today',
      // Plain labels: notes are plain text, and the title carries the date.
      content: 'Mood:\n\n\nWins:\n\n\nLessons:\n\n\nTomorrow:\n',
      preview: 'Track wins, lessons, and tomorrow\'s focus.',
      tags: ['journal'],
    ),
    NoteTemplate(
      name: 'Meeting notes',
      icon: Icons.groups_outlined,
      title: 'Meeting — $today',
      content: 'Attendees:\n\n\nAgenda:\n\n\nNotes:\n\n\nAction items:\n- [ ] \n',
      preview: 'Capture attendees, agenda, and action items.',
      tags: ['meeting'],
    ),
    NoteTemplate(
      name: 'Daily expenses',
      icon: Icons.account_balance_wallet_outlined,
      title: 'Expenses — $today',
      content: '',
      preview: 'Log your daily spend with auto-totals.',
      tags: ['finance'],
      type: 'expense',
      currency: 'PHP',
    ),
    NoteTemplate(
      name: 'To-do list',
      icon: Icons.checklist_outlined,
      title: 'To-do — $today',
      // Empty on purpose: a blank `- [ ] ` line rendered as an untypeable
      // phantom row and hid the checklist's "Add your first to-do" state.
      content: '',
      preview: 'Build a checklist and track progress.',
      tags: ['todo'],
      type: 'todo',
    ),
  ];
}
