import 'package:flutter_test/flutter_test.dart';
import 'package:typed/models/note.dart';
import 'package:typed/utils/onboarding.dart';

void main() {
  final at = DateTime(2026, 12, 10, 9, 20);
  String starter() => createStarterTasks(at, voice: true).content;

  String allTicked() => starter().replaceAll('- [ ]', '- [x]');

  test('only the example lines go', () {
    expect(withoutExamples('${starter()}\n- [ ] Buy rice'), '- [ ] Buy rice');
    final silent = createStarterTasks(at, voice: false).content;
    expect(withoutExamples('$silent\n- [ ] Buy rice'), '- [ ] Buy rice');
  });

  test('ticked and moved examples still count', () {
    expect(
      withoutExamples(
        '- [x] Swipe me right to finish — Fri, Dec 11\n- [ ] Buy rice',
      ),
      '- [ ] Buy rice',
    );
  });

  test('an edited example is mine', () {
    const mine = '- [ ] Swipe me right to finish the report';
    expect(withoutExamples(mine), mine);
  });

  test('a step of mine keeps the example above it', () {
    const content = '- [ ] Plan the weekend\n  - [ ] Book the van';
    expect(withoutExamples(content), content);
  });

  test('a line of prose does not part my step from its example', () {
    const content =
        '- [ ] Plan the weekend\nbring snacks\n  - [ ] Book the van';
    expect(withoutExamples(content), content);
  });

  test('a tab-indented step is read as Home reads it', () {
    const content =
        '- [ ] Plan the weekend\n'
        '  - [ ] Tap “2 subtasks” to see the steps\n'
        '\t- [ ] Book the van';
    expect(withoutExamples(content), content);
  });

  test('only the first of two equal lines goes', () {
    expect(
      withoutExamples('- [ ] Plan the weekend\n- [ ] Plan the weekend'),
      '- [ ] Plan the weekend',
    );
  });

  test('clearing twice changes nothing more', () {
    final once = withoutExamples('${starter()}\n- [ ] Buy rice');
    expect(withoutExamples(once), once);
  });

  test('done depends only on the examples', () {
    expect(examplesDone('${allTicked()}\n- [ ] Buy rice'), isTrue);
    expect(
      examplesDone(allTicked().replaceFirst('- [x] Plan', '- [ ] Plan')),
      isFalse,
    );
    expect(examplesDone('- [ ] Buy rice'), isTrue);
  });

  test('my formatting survives', () {
    final note = Note(
      id: 'n_starter',
      title: 'Try these',
      content: '',
      tags: [],
    );
    note.doc = [
      {'insert': 'Swipe me right to finish'},
      {
        'insert': '\n',
        'attributes': {'list': 'unchecked'},
      },
      {'insert': 'Buy '},
      {
        'insert': 'rice',
        'attributes': {'bold': true},
      },
      {
        'insert': '\n',
        'attributes': {'list': 'unchecked'},
      },
    ];
    expect(note.content, contains('Swipe me right to finish'));

    note.content = withoutExamples(note.content);

    expect(note.content.trim(), '- [ ] Buy rice');
    expect(
      note.doc.any(
        (op) =>
            op['insert'] == 'rice' &&
            (op['attributes'] as Map?)?['bold'] == true,
      ),
      isTrue,
      reason: '${note.doc}',
    );
  });
}
