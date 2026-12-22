/// A note's body as rich text: Quill's Delta ops (`{'insert': …,
/// 'attributes': …}`), one paragraph per line.
///
/// The rest of the app reads notes as plain text lines ([projectLines]):
/// a checklist line reads `- [ ] Buy eggs`, a bullet `• milk`, a numbered
/// line `1. one`, a heading `# Title`, a quote `> words`, a divider `---`.
/// Bold, italic and the other inline styles have no marks in that view.
/// Code that edits notes by line (ticking a task, moving it to tomorrow,
/// voice adding tasks) keeps writing those lines; [mergeLines] lays the
/// edit back onto the rich lines, so formatting on lines it did not touch
/// survives, and a changed line keeps the styles of the text it kept.
library;

/// One line of a note: its inline runs (no '\n') and its line format.
class DocLine {
  /// Inline runs: `{'insert': String, 'attributes'?: Map}`; or one embed
  /// (`{'insert': {'divider': true}}`).
  final List<Map<String, dynamic>> ops;

  /// The line's own attributes (list, header, blockquote, indent).
  final Map<String, dynamic> block;

  const DocLine(this.ops, [this.block = const {}]);

  /// The line's text, embeds left out.
  String get text => ops.map((o) => o['insert']).whereType<String>().join();

  bool get isDivider =>
      ops.length == 1 &&
      ops.first['insert'] is Map &&
      (ops.first['insert'] as Map).containsKey('divider');
}

/// Splits Delta ops into lines. A trailing run without '\n' still counts.
List<DocLine> linesOf(List<dynamic> ops) {
  final lines = <DocLine>[];
  var current = <Map<String, dynamic>>[];
  for (final raw in ops) {
    final op = Map<String, dynamic>.from(raw as Map);
    final insert = op['insert'];
    final attrs = op['attributes'] == null
        ? null
        : Map<String, dynamic>.from(op['attributes'] as Map);
    if (insert is! String) {
      if (insert is Map && insert.containsKey('divider')) {
        current.add({
          'insert': {'divider': true},
        });
      }
      continue;
    }
    final parts = insert.split('\n');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        current.add({'insert': parts[i], 'attributes': ?attrs});
      }
      if (i < parts.length - 1) {
        lines.add(DocLine(current, attrs ?? const {}));
        current = [];
      }
    }
  }
  if (current.isNotEmpty) lines.add(DocLine(current));
  return lines;
}

/// Lines back to Delta ops. Quill needs the document to end with '\n',
/// which the last line's own '\n' provides.
List<Map<String, dynamic>> opsOf(List<DocLine> lines) {
  final ops = <Map<String, dynamic>>[];
  for (final l in lines) {
    ops.addAll(l.ops.map(Map<String, dynamic>.from));
    ops.add({
      'insert': '\n',
      if (l.block.isNotEmpty) 'attributes': Map<String, dynamic>.from(l.block),
    });
  }
  if (ops.isEmpty) ops.add({'insert': '\n'});
  return ops;
}

/// The plain view of [lines], one string per line.
List<String> projectLines(List<DocLine> lines) {
  final out = <String>[];
  // Running numbers for numbered lists, per indent level.
  final counters = <int, int>{};
  for (final l in lines) {
    final b = l.block;
    final indent = (b['indent'] as num?)?.toInt() ?? 0;
    final pad = '  ' * indent;
    final list = b['list'];
    if (list != 'ordered') {
      counters.removeWhere((level, _) => level >= indent);
    } else {
      counters.removeWhere((level, _) => level > indent);
    }
    if (l.isDivider) {
      out.add('---');
    } else if (list == 'unchecked' || list == 'checked') {
      out.add('$pad- [${list == 'checked' ? 'x' : ' '}] ${l.text}');
    } else if (list == 'bullet') {
      out.add('$pad• ${l.text}');
    } else if (list == 'ordered') {
      final n = (counters[indent] ?? 0) + 1;
      counters[indent] = n;
      out.add('$pad$n. ${l.text}');
    } else if (b['header'] != null) {
      out.add('${'#' * (b['header'] as num).toInt()} ${l.text}');
    } else if (b['blockquote'] == true) {
      out.add('> ${l.text}');
    } else {
      out.add('$pad${l.text}');
    }
  }
  return out;
}

final RegExp _kLine = RegExp(
  r'^([ \t]*)(?:'
  r'[-*+•]\s+\[([ xX])\](?:\s(.*))?' // 2, 3: task
  r'|[-*+•]\s(.*)' // 4: bullet
  r'|(\d+)[.)]\s(.*)' // 5, 6: numbered
  r'|(#{1,3})\s(.*)' // 7, 8: heading
  r'|>\s?(.*)' // 9: quote
  r')$',
);

int _indentOf(String lead) {
  var width = 0;
  for (final ch in lead.split('')) {
    width += ch == '\t' ? 4 : 1;
  }
  return width ~/ 2;
}

/// Reads one plain line back into a rich line. With [inline], `**bold**`,
/// `*italic*`/`_italic_` and `~~strike~~` become styles (for notes written
/// before rich text; never for lines the app writes, where a literal `*`
/// is just a character).
DocLine parseLine(String line, {bool inline = false}) {
  if (line.trim() == '---') {
    return const DocLine([
      {
        'insert': {'divider': true},
      },
    ]);
  }
  final m = _kLine.firstMatch(line);
  List<Map<String, dynamic>> runs(String t) =>
      inline ? _inlineRuns(t) : [if (t.isNotEmpty) {'insert': t}];
  if (m == null) {
    final lead = RegExp(r'^[ \t]*').firstMatch(line)!.group(0)!;
    final indent = _indentOf(lead);
    // Leading spaces on plain text stay as typed unless they make a whole
    // indent step.
    if (indent > 0 && line.trim().isNotEmpty) {
      return DocLine(runs(line.substring(lead.length)), {'indent': indent});
    }
    return DocLine(runs(line));
  }
  final indent = _indentOf(m.group(1)!);
  Map<String, dynamic> block(Map<String, dynamic> b) => {
    ...b,
    if (indent > 0) 'indent': indent,
  };
  if (m.group(2) != null) {
    final done = m.group(2)!.toLowerCase() == 'x';
    return DocLine(
      runs(m.group(3) ?? ''),
      block({'list': done ? 'checked' : 'unchecked'}),
    );
  }
  if (m.group(4) != null) {
    return DocLine(runs(m.group(4)!), block({'list': 'bullet'}));
  }
  if (m.group(5) != null) {
    return DocLine(runs(m.group(6)!), block({'list': 'ordered'}));
  }
  if (m.group(7) != null) {
    return DocLine(runs(m.group(8)!), {'header': m.group(7)!.length});
  }
  return DocLine(runs(m.group(9) ?? ''), const {'blockquote': true});
}

final RegExp _kInline = RegExp(
  r'\*\*(.+?)\*\*|__(.+?)__|~~(.+?)~~|(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])|(?<!\w)_(?!\s)(.+?)(?<!\s)_(?!\w)',
);

List<Map<String, dynamic>> _inlineRuns(String text) {
  final out = <Map<String, dynamic>>[];
  var at = 0;
  for (final m in _kInline.allMatches(text)) {
    if (m.start > at) out.add({'insert': text.substring(at, m.start)});
    final String inner;
    final Map<String, dynamic> attrs;
    if (m.group(1) != null || m.group(2) != null) {
      inner = m.group(1) ?? m.group(2)!;
      attrs = {'bold': true};
    } else if (m.group(3) != null) {
      inner = m.group(3)!;
      attrs = {'strike': true};
    } else {
      inner = m.group(4) ?? m.group(5)!;
      attrs = {'italic': true};
    }
    out.add({'insert': inner, 'attributes': attrs});
    at = m.end;
  }
  if (at < text.length) out.add({'insert': text.substring(at)});
  return out;
}

/// Lays [next] (plain lines, as code edited them) onto [old] (the rich
/// lines they came from). Lines that read the same keep their formatting;
/// a changed line keeps the styled runs of the text it shares with the old
/// line at the start and the end, and takes its line format from [next].
List<DocLine> mergeLines(List<DocLine> old, List<String> next) {
  final before = projectLines(old);
  // Trim what is the same at both ends; edits are usually one line.
  var head = 0;
  while (head < before.length &&
      head < next.length &&
      before[head] == next[head]) {
    head++;
  }
  var tail = 0;
  while (tail < before.length - head &&
      tail < next.length - head &&
      before[before.length - 1 - tail] == next[next.length - 1 - tail]) {
    tail++;
  }
  final oldMid = old.sublist(head, old.length - tail);
  final beforeMid = before.sublist(head, before.length - tail);
  final nextMid = next.sublist(head, next.length - tail);

  // Longest common run of identical lines in the middle.
  final n = beforeMid.length, m = nextMid.length;
  final lcs = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      lcs[i][j] = beforeMid[i] == nextMid[j]
          ? lcs[i + 1][j + 1] + 1
          : (lcs[i + 1][j] > lcs[i][j + 1] ? lcs[i + 1][j] : lcs[i][j + 1]);
    }
  }
  final mid = <DocLine>[];
  final removed = <DocLine>[];
  final added = <String>[];
  void flush() {
    for (var k = 0; k < added.length; k++) {
      final parsed = parseLine(added[k]);
      mid.add(
        k < removed.length && !parsed.isDivider && !removed[k].isDivider
            ? DocLine(_retext(removed[k].ops, parsed.text), parsed.block)
            : parsed,
      );
    }
    removed.clear();
    added.clear();
  }

  var i = 0, j = 0;
  while (i < n || j < m) {
    if (i < n && j < m && beforeMid[i] == nextMid[j]) {
      flush();
      mid.add(oldMid[i]);
      i++;
      j++;
    } else if (j < m && (i == n || lcs[i][j + 1] >= lcs[i + 1][j])) {
      added.add(nextMid[j++]);
    } else {
      removed.add(oldMid[i++]);
    }
  }
  flush();
  return [
    ...old.sublist(0, head),
    ...mid,
    ...old.sublist(old.length - tail),
  ];
}

/// [ops] rewritten to read [text], keeping the styles of the shared start
/// and end.
List<Map<String, dynamic>> _retext(
  List<Map<String, dynamic>> ops,
  String text,
) {
  final oldText = ops.map((o) => o['insert']).whereType<String>().join();
  if (oldText == text) return ops;
  var p = 0;
  while (p < oldText.length && p < text.length && oldText[p] == text[p]) {
    p++;
  }
  var s = 0;
  while (s < oldText.length - p &&
      s < text.length - p &&
      oldText[oldText.length - 1 - s] == text[text.length - 1 - s]) {
    s++;
  }
  return [
    ..._slice(ops, 0, p),
    if (p < text.length - s) {'insert': text.substring(p, text.length - s)},
    ..._slice(ops, oldText.length - s, oldText.length),
  ];
}

List<Map<String, dynamic>> _slice(
  List<Map<String, dynamic>> ops,
  int from,
  int to,
) {
  final out = <Map<String, dynamic>>[];
  var at = 0;
  for (final op in ops) {
    final t = op['insert'];
    if (t is! String) continue;
    final start = at, end = at + t.length;
    at = end;
    final a = start > from ? start : from;
    final b = end < to ? end : to;
    if (a < b) {
      out.add({
        'insert': t.substring(a - start, b - start),
        if (op['attributes'] != null) 'attributes': op['attributes'],
      });
    }
  }
  return out;
}
