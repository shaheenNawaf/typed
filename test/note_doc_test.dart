import 'package:flutter_test/flutter_test.dart';
import 'package:typed/models/note.dart';
import 'package:typed/models/note_doc.dart';

Note note(String content) =>
    Note(id: 'n', title: 't', content: content, tags: const []);

Map<String, dynamic> bold(String t) => {
  'insert': t,
  'attributes': {'bold': true},
};

void main() {
  group('plain view', () {
    test('every line kind reads back the same', () {
      const text =
          'Plan\n'
          '- [ ] Buy eggs — Thu, Dec 10, 2 PM\n'
          '  - [x] Small step\n'
          '• milk\n'
          '  • oat\n'
          '1. one\n'
          '2. two\n'
          '# Title\n'
          '## Sub\n'
          '> said\n'
          '---\n'
          '\n'
          'end';
      final lines = text.split('\n').map(parseLine).toList();
      expect(projectLines(lines), text.split('\n'));
      expect(projectLines(linesOf(opsOf(lines))), text.split('\n'));
    });

    test('a task is a checklist line, a ticked one is checked', () {
      expect(parseLine('- [ ] Buy eggs').block, {'list': 'unchecked'});
      expect(parseLine('- [x] Buy eggs').block, {'list': 'checked'});
      expect(parseLine('  - [ ] Sub').block, {
        'list': 'unchecked',
        'indent': 1,
      });
      expect(parseLine('- [ ] ').text, '');
      expect(parseLine('- [ ]').block, {'list': 'unchecked'});
    });

    test('numbers count per list and restart after other lines', () {
      final lines = [
        const DocLine([
          {'insert': 'a'},
        ], {'list': 'ordered'}),
        const DocLine([
          {'insert': 'b'},
        ], {'list': 'ordered'}),
        const DocLine([
          {'insert': 'x'},
        ]),
        const DocLine([
          {'insert': 'c'},
        ], {'list': 'ordered'}),
      ];
      expect(projectLines(lines), ['1. a', '2. b', 'x', '1. c']);
    });

    test('bold and italic have no marks in the plain view', () {
      final lines = linesOf([
        {'insert': 'Buy '},
        bold('fresh'),
        {'insert': ' eggs'},
        {
          'insert': '\n',
          'attributes': {'list': 'unchecked'},
        },
      ]);
      expect(projectLines(lines), ['- [ ] Buy fresh eggs']);
    });

    test('old notes: marks become styles; app lines keep literal stars', () {
      final old = parseLine('Make **this** *count*', inline: true);
      expect(old.text, 'Make this count');
      expect(old.ops[1], bold('this'));
      expect(old.ops[3]['attributes'], {'italic': true});
      expect(parseLine('2*3 is 6').text, '2*3 is 6');
      expect(parseLine('Make **this**').text, 'Make **this**');
    });
  });

  group('editing by line keeps formatting', () {
    test('ticking a task keeps its bold word', () {
      final n = note('');
      n.doc = [
        {'insert': 'Call '},
        bold('Mom'),
        {
          'insert': '\n',
          'attributes': {'list': 'unchecked'},
        },
        {'insert': 'Notes in '},
        bold('bold'),
        {'insert': '\n'},
      ];
      expect(n.content, '- [ ] Call Mom\nNotes in bold\n');
      n.content = '- [x] Call Mom\nNotes in bold\n';
      expect(n.lines[0].block, {'list': 'checked'});
      expect(n.lines[0].ops, [
        {'insert': 'Call '},
        bold('Mom'),
      ]);
      expect(n.lines[1].ops[1], bold('bold'));
    });

    test('moving a task to tomorrow keeps the styled title', () {
      final n = note('');
      n.doc = [
        bold('Dentist'),
        {'insert': ' — Thu, Dec 10\n', 'attributes': null},
      ];
      final ops = List.of(n.doc);
      ops.last = {
        'insert': '\n',
        'attributes': {'list': 'unchecked'},
      };
      n.doc = ops;
      n.content = '- [ ] Dentist — Fri, Dec 11\n';
      expect(n.lines.single.ops.first, bold('Dentist'));
      expect(n.lines.single.text, 'Dentist — Fri, Dec 11');
    });

    test('lines added and removed around formatted ones', () {
      final n = note('');
      n.doc = [
        bold('Keep'),
        {'insert': '\nGone\n'},
      ];
      n.content = 'New first\nKeep\n- [ ] Added\n';
      expect(n.lines.map((l) => l.text), ['New first', 'Keep', 'Added']);
      expect(n.lines[1].ops.single, bold('Keep'));
      expect(n.lines[2].block, {'list': 'unchecked'});
    });

    test('the content written is the content read', () {
      final n = note('- [ ] Buy eggs\n- [ ] Call the bank\n');
      n.content = '- [ ] Buy eggs\n- [x] Call the bank\n';
      expect(n.content, '- [ ] Buy eggs\n- [x] Call the bank\n');
    });
  });

  group('images and storage', () {
    test('images stay attachments at the end, out of the rich text', () {
      final n = note('Hello\n\n![image](a.png)\n');
      expect(n.lines.map((l) => l.text), ['Hello']);
      n.doc = [
        {'insert': 'Hello there\n'},
      ];
      expect(n.content, 'Hello there\n\n![image](a.png)\n');
    });

    test('a saved note comes back with its formatting', () {
      final n = note('');
      n.doc = [
        bold('Big'),
        {
          'insert': '\n',
          'attributes': {'header': 1},
        },
        {'insert': 'body\n'},
      ];
      final again = Note.fromJson(n.toJson());
      expect(again.doc, n.doc);
      expect(again.content, '# Big\nbody\n');
    });

    test('a note saved before rich text loads with styles', () {
      final json = note('Hi **there**\n- milk\n- [ ] task\n').toJson()
        ..remove('doc');
      final again = Note.fromJson(json);
      expect(again.content, 'Hi there\n• milk\n- [ ] task\n');
      expect(again.lines.first.ops[1], bold('there'));
    });
  });

  group('voice', () {
    test('voice tasks added to a note keep its formatting; Undo too', () {
      final n = note('');
      n.doc = [
        bold('Groceries'),
        {
          'insert': '\n',
          'attributes': {'header': 1},
        },
        {'insert': 'Eggs'},
        {
          'insert': '\n',
          'attributes': {'list': 'unchecked'},
        },
      ];
      // As Home's _appendVoiceTasks writes it.
      final before = n.content;
      n.content = '$before- [ ] Buy bread\n';
      expect(n.lines.map((l) => l.block['list']), [
        null,
        'unchecked',
        'unchecked',
      ]);
      expect(n.lines.first.ops.single, bold('Groceries'));
      // Undo removes exactly the added line.
      final all = n.content.split('\n')..remove('- [ ] Buy bread');
      n.content = all.join('\n');
      expect(n.lines.map((l) => l.text), ['Groceries', 'Eggs']);
      expect(n.lines.first.ops.single, bold('Groceries'));
    });

    test('a voice list is a checklist in the rich text', () {
      final n = note('- [ ] Buy eggs\n- [ ] Call the bank\n');
      expect(n.doc, [
        {'insert': 'Buy eggs'},
        {
          'insert': '\n',
          'attributes': {'list': 'unchecked'},
        },
        {'insert': 'Call the bank'},
        {
          'insert': '\n',
          'attributes': {'list': 'unchecked'},
        },
      ]);
    });
  });
}
