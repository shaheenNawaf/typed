import 'package:flutter_test/flutter_test.dart';
import 'package:typed/widgets/note_body_controller.dart';

void main() {
  test('a note without images is its text, unchanged', () {
    const stored = '# Title\n\n- [ ] call Mama\nplain words  \n';
    final c = NoteBodyController(content: stored);
    expect(c.text, stored);
    expect(c.images, isEmpty);
    expect(c.content, stored);
  });

  test('image lines are kept out of the text and saved at the end', () {
    final c = NoteBodyController(
      content: 'Receipt\n![image](/data/img_1.jpg)\nfrom lunch\n',
    );
    expect(c.text, 'Receipt\nfrom lunch');
    expect(c.images, ['![image](/data/img_1.jpg)']);
    expect(c.content, 'Receipt\nfrom lunch\n\n![image](/data/img_1.jpg)\n');
  });

  test('saved content loads back to the same text and images', () {
    final c = NoteBodyController(content: 'Hello')
      ..addImage('data:image/png;base64,AAAA')
      ..addImage('/x/b.png');
    final again = NoteBodyController(content: c.content);
    expect(again.text, 'Hello');
    expect(again.images, c.images);
    expect(again.content, c.content);
  });

  test('a note that is only an image keeps no blank text', () {
    final c = NoteBodyController()..addImage('/x/a.png');
    expect(c.content, '![image](/x/a.png)\n');
    expect(NoteBodyController(content: c.content).text, '');
  });

  test('removing the last image leaves just the text', () {
    final c = NoteBodyController(content: 'Note\n\n![image](/x/a.png)\n')
      ..removeImage(0);
    expect(c.content, 'Note');
  });

  test('imageSource reads only whole image lines', () {
    expect(imageSource('![image](/x/a b.png)'), '/x/a b.png');
    expect(imageSource('see ![image](/x/a.png) here'), isNull);
    expect(imageSource('- [ ] task'), isNull);
  });
}
