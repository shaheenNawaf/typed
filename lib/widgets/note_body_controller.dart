import 'package:flutter/widgets.dart';

/// One stored image line: `![alt](src)` alone on its line.
final RegExp _kImageLine = RegExp(r'^\s*!\[[^\]\n]*\]\(([^)\n]+)\)\s*$');

/// The image source in a stored image line, or null when [line] is not one.
String? imageSource(String line) => _kImageLine.firstMatch(line)?.group(1);

/// A note's body as plain text.
///
/// Notes are stored as text with two kinds of structured lines: tasks
/// (`- [ ] …`, which stay in the text) and images (`![image](src)`). Image
/// lines are kept out of the field: a web image is a long base64 data URI
/// that would flood it. The editor shows them as attachments under the
/// text, and [content] puts them back, at the end, for saving.
class NoteBodyController extends TextEditingController {
  NoteBodyController({String content = ''}) {
    this.content = content;
  }

  /// The note's image lines, as stored.
  final List<String> images = [];

  /// The note as stored: the text, then its images.
  String get content {
    if (images.isEmpty) return text;
    final body = text.trimRight();
    final attached = images.join('\n');
    return body.isEmpty ? '$attached\n' : '$body\n\n$attached\n';
  }

  /// Loads a stored note, keeping the caret where it was when possible.
  set content(String value) {
    final lines = value.split('\n');
    images
      ..clear()
      ..addAll(lines.where((l) => imageSource(l) != null).map((l) => l.trim()));
    final body = images.isEmpty
        ? value
        : lines.where((l) => imageSource(l) == null).join('\n').trimRight();
    final offset = selection.isValid
        ? selection.baseOffset.clamp(0, body.length)
        : body.length;
    this.value = TextEditingValue(
      text: body,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  /// Adds an image to the end of the note.
  void addImage(String src, {String alt = 'image'}) {
    images.add('![$alt]($src)');
    notifyListeners();
  }

  /// Removes the image at [index].
  void removeImage(int index) {
    images.removeAt(index);
    notifyListeners();
  }
}
