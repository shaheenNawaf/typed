import 'money_entry.dart';
import 'note_doc.dart';

/// An image line as stored in [Note.content]: `![alt](src)` alone on its
/// line. Images are attachments, never part of the rich text.
final RegExp kImageLine = RegExp(r'^\s*!\[[^\]\n]*\]\(([^)\n]+)\)\s*$');

class Note {
  String id;
  String title;

  /// The body as rich text ([doc]) is what the note is. [content] is its
  /// plain view, which the rest of the app reads and edits by line: tasks
  /// as `- [ ] …`, images as `![image](src)` at the end. See note_doc.dart.
  String _content;
  List<DocLine>? _lines;

  /// Read from storage written before rich text: `**bold**` and friends in
  /// it become styles when the lines are first needed.
  final bool _legacyMarks;

  String get content => _content;

  /// Edits the note through its plain view. Lines that read the same keep
  /// their formatting (see [mergeLines]).
  set content(String value) {
    if (value == _content) return;
    final lines = _lines;
    if (lines != null) _lines = mergeLines(lines, _bodyLines(value));
    _content = value;
  }

  /// The rich text as Quill Delta ops.
  List<Map<String, dynamic>> get doc => opsOf(lines);

  /// The rich text as lines.
  List<DocLine> get lines => _lines ??= [
    for (final l in _bodyLines(_content)) parseLine(l, inline: _legacyMarks),
  ];

  /// Replaces the rich text (the editor's save). Images are kept.
  set doc(List<dynamic> ops) {
    _lines = linesOf(ops);
    final body = projectLines(_lines!);
    while (body.isNotEmpty && body.last.trim().isEmpty) {
      body.removeLast();
    }
    final text = body.isEmpty ? '' : '${body.join('\n')}\n';
    final images = imageLines;
    _content = images.isEmpty
        ? text
        : text.isEmpty
        ? '${images.join('\n')}\n'
        : '$text\n${images.join('\n')}\n';
  }

  /// The image lines in [content], in order.
  List<String> get imageLines => [
    for (final l in _content.split('\n'))
      if (kImageLine.hasMatch(l)) l.trim(),
  ];

  /// The text lines of [value]: image lines and trailing blank lines left
  /// out.
  static List<String> _bodyLines(String value) {
    final out = [
      for (final l in value.split('\n'))
        if (!kImageLine.hasMatch(l)) l,
    ];
    while (out.isNotEmpty && out.last.trim().isEmpty) {
      out.removeLast();
    }
    return out;
  }

  List<String> tags;
  List<String> imagePaths;
  bool isArchived;
  bool isDeleted;
  String type;
  String? currency;
  bool isPinned;
  DateTime? viewedAt;
  List<MoneyEntry> amounts;
  DateTime createdAt;
  DateTime updatedAt;

  Note({
    required this.id,
    required this.title,
    required String content,
    required this.tags,
    List<dynamic>? doc,
    bool legacyMarks = false,
    List<String>? imagePaths,
    this.isArchived = false,
    this.isDeleted = false,
    this.type = 'text',
    this.currency,
    this.isPinned = false,
    this.viewedAt,
    List<MoneyEntry>? amounts,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : _content = content,
        _legacyMarks = legacyMarks && doc == null,
        _lines = doc == null ? null : linesOf(doc),
        imagePaths = imagePaths ?? <String>[],
        amounts = amounts ?? <MoneyEntry>[],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'doc': doc,
        'tags': tags,
        'imagePaths': imagePaths,
        'isArchived': isArchived,
        'isDeleted': isDeleted,
        'type': type,
        'currency': currency,
        'isPinned': isPinned,
        'viewedAt': viewedAt?.toIso8601String(),
        'amounts': amounts.map((e) => e.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> json) {
    final note = _fromJson(json);
    // Saved before rich text: read it once into rich lines and show the
    // plain view of those (marks gone, bullets as •).
    if (json['doc'] == null && note._content.isNotEmpty) note.doc = note.doc;
    return note;
  }

  static Note _fromJson(Map<String, dynamic> json) => Note(
        id: json['id'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        doc: json['doc'] as List<dynamic>?,
        // Saved before rich text: its **marks** become styles.
        legacyMarks: true,
        tags: (json['tags'] as List).map((e) => e as String).toList(),
        imagePaths: (json['imagePaths'] as List?)
                ?.map((e) => e as String)
                .toList() ??
            <String>[],
        isArchived: (json['isArchived'] as bool?) ?? false,
        isDeleted: (json['isDeleted'] as bool?) ?? false,
        type: (json['type'] as String?) ?? 'text',
        currency: json['currency'] as String?,
        isPinned: (json['isPinned'] as bool?) ?? false,
        viewedAt: json['viewedAt'] != null
            ? DateTime.parse(json['viewedAt'] as String)
            : null,
        amounts: (json['amounts'] as List?)
                ?.map((e) => MoneyEntry.fromJson(e as Map<String, dynamic>))
                .toList() ??
            <MoneyEntry>[],
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
        updatedAt: json['updatedAt'] != null
            ? DateTime.parse(json['updatedAt'] as String)
            : DateTime.now(),
      );
}
