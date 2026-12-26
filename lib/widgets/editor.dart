import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../utils/category_icon.dart';
import '../models/money_entry.dart';
import '../models/note.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/fonts.dart';
import '../theme/theme_controller.dart';
import '../utils/date_format.dart';
import '../utils/finance_utils.dart';
import '../utils/id.dart';
import '../utils/markdown_display.dart';
import '../utils/note_kind.dart';
import 'editor_toolbar.dart';
import 'entry_sheet.dart';
import 'image_picker_sheet.dart';
import 'note_body_controller.dart';
import 'rich_body.dart';
import 'voice_memo_sheet.dart';
import '../utils/notifications.dart';
import '../voice/transcriber.dart';
import 'land_glow.dart';
import 'swipe_row.dart';
import 'task_row.dart';

class Editor extends StatefulWidget {
  final Note? note;
  final ValueChanged<String> onTitleChange;
  final ValueChanged<String> onContentChange;

  /// A checklist row was ticked (true) or unticked (false) in the panel, so
  /// Home's "finished today" count sees ticks made inside an open list.
  final ValueChanged<bool>? onTaskToggled;
  final ValueChanged<String> onImageAdded;
  final ValueChanged<String> onTypeChange;
  final ValueChanged<String> onCurrencyChange;
  final ValueChanged<List<MoneyEntry>> onAmountsChange;
  final ValueChanged<List<String>> onTagsChange;
  final void Function(Note)? onArchive;
  final void Function(Note)? onDelete;
  final void Function(Note)? onTogglePin;
  final List<String> customCategories;
  final List<String> recentCategories;
  final void Function(String)? onCategoryUsed;
  final VoidCallback? onSaveNow;
  final VoidCallback? onToggleContext;
  final bool contextPanelOpen;

  /// 'idle' | 'saving' | 'saved' — surfaces the otherwise-invisible
  /// debounced autosave.
  final String saveState;

  const Editor({
    super.key,
    required this.note,
    required this.onTitleChange,
    required this.onContentChange,
    this.onTaskToggled,
    required this.onImageAdded,
    required this.onTypeChange,
    required this.onCurrencyChange,
    required this.onAmountsChange,
    required this.onTagsChange,
    this.onArchive,
    this.onDelete,
    this.onTogglePin,
    this.customCategories = const [],
    this.recentCategories = const [],
    this.onCategoryUsed,
    this.onSaveNow,
    this.onToggleContext,
    this.contextPanelOpen = false,
    this.saveState = 'idle',
  });

  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late TextEditingController _titleCtrl;
  late NoteBodyController _contentCtrl;

  /// The rich text of a prose note. [_contentCtrl] mirrors its plain view
  /// (and holds the images) for everything that reads lines.
  QuillController? _quill;
  RichShortcuts? _shortcuts;
  StreamSubscription<DocChange>? _quillSub;

  /// The note content the rich text was last loaded from or saved as; a
  /// different content means it changed outside the editor.
  String? _quillContent;

  /// The "Aa" format row is open.
  bool _formatOpen = false;
  final ScrollController _bodyScroll = ScrollController();
  late TextEditingController _newTagCtrl;
  final FocusNode _titleFocus = FocusNode();
  final FocusNode _newTagFocus = FocusNode();
  final FocusNode _contentFocus = FocusNode();
  final FocusNode _descFocus = FocusNode();
  late TextEditingController _descCtrl;
  bool _editingDescription = false;
  bool _descHover = false;
  bool _addingTag = false;
  final ImagePicker _picker = ImagePicker();
  final TextRecognizer? _textRecognizer = kIsWeb
      ? null
      : TextRecognizer(script: TextRecognitionScript.latin);
  int? _checklistEditIdx;

  /// Done lines in an open list fold under "Completed" until asked for.
  bool _showCompleted = false;
  final TextEditingController _checklistAddCtrl = TextEditingController();
  final TextEditingController _checklistEditCtrl = TextEditingController();
  final FocusNode _checklistEditFocus = FocusNode();
  final FocusNode _checklistAddFocus = FocusNode();

  double get _horizontalPad {
    return MediaQuery.of(context).size.width >= 1024 ? 32.0 : 20.0;
  }

  /// The Settings font choice must reach the writing surface; this replaces
  /// the DM Sans this file previously hardcoded into every style.
  FontOption get _fontOption =>
      ThemeController.instance?.font ?? kFontOptions.first;

  TextStyle _editorFont({
    bool display = false,
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    final font = _fontOption;
    if (!font.usesGoogleFonts) {
      return TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }
    return GoogleFonts.getFont(
      display
          ? (font.displayFontFamily ?? font.uiFontFamily)
          : font.uiFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.note?.title ?? '');
    _contentCtrl = NoteBodyController(content: widget.note?.content ?? '');
    _newTagCtrl = TextEditingController();
    _descCtrl = TextEditingController(text: widget.note?.content ?? '');
    _lastSyncedContent = widget.note?.content;
  }

  @override
  void dispose() {
    _bodyScroll.dispose();
    _titleFocus.dispose();
    _newTagFocus.dispose();
    _contentFocus.dispose();
    _descFocus.dispose();
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _quillSub?.cancel();
    _shortcuts?.dispose();
    _quill?.dispose();
    _descCtrl.dispose();
    _newTagCtrl.dispose();
    _checklistAddCtrl.dispose();
    _checklistEditCtrl.dispose();
    _checklistEditFocus.dispose();
    _checklistAddFocus.dispose();
    try {
      _textRecognizer?.close();
    } catch (_) {}
    super.dispose();
  }

  @override
  void didUpdateWidget(Editor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.note?.id != oldWidget.note?.id) {
      _titleCtrl.text = widget.note?.title ?? '';
      _contentCtrl.content = widget.note?.content ?? '';
      // Per-note transient UI must not bleed into the next note.
      _addingTag = false;
      _editingDescription = false;
      _descCtrl.text = widget.note?.content ?? '';
      _lastSyncedContent = widget.note?.content;
      _newTagCtrl.clear();
      _checklistEditIdx = null;
      return;
    }
    // Same note, but its content changed outside this editor (e.g. a
    // checklist item toggled from the note list while the note is open on
    // desktop). Resync so the next local edit does not overwrite the
    // external change with stale controller text. A focused field wins —
    // the user's in-flight typing is authoritative over a background change.
    //
    // "Focused" alone is not in-flight typing, though: on Android a field
    // keeps focus after the app is backgrounded, so a to-do ticked on the
    // home-screen widget was reverted by the next keystroke. A field whose
    // text still equals what this editor last synced has no unsaved typing
    // and takes the external change even while focused.
    final note = widget.note;
    if (note == null) return;
    if (!_titleFocus.hasFocus && _titleCtrl.text != note.title) {
      _titleCtrl.value = TextEditingValue(text: note.title);
    }
    if (_contentCtrl.content != note.content &&
        (!_contentFocus.hasFocus ||
            _contentCtrl.content == _lastSyncedContent)) {
      _contentCtrl.content = note.content;
    }
    // The finance description mirrors the same content. It was only filled
    // on note switch, so turning a note into Expense/Income and then typing
    // in the title wrote the stale description back over body edits.
    if (_descCtrl.text != note.content &&
        (!_descFocus.hasFocus || _descCtrl.text == _lastSyncedContent)) {
      _descCtrl.text = note.content;
    }
    _lastSyncedContent = note.content;
  }

  /// The note content as of this editor's last sync in either direction.
  String? _lastSyncedContent;

  /// The checklist panel only renders `- [ ]` lines, so it is used only when
  /// that is all the note holds. A task note that also carries prose (the
  /// "Managing Tasks" guide, a pasted plan) opens in the regular editor,
  /// which shows every line and still renders the checkboxes.
  bool get _isChecklistNote {
    if (widget.note?.type != 'todo') return false;
    return _contentCtrl.text
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .every(_checklistLine.hasMatch);
  }

  static final _checklistLine = RegExp(r'^\s*[-*+]\s+\[[ xX]\]\s+');

  /// Prose notes are rich text; lists and money keep their own views.
  bool get _usesRich => !_isFinanceNote && !_isChecklistNote;

  /// Loads the note into the rich editor, or reloads it after a change from
  /// outside (a task ticked on Home, dictation, an image scan).
  void _syncQuill() {
    final note = widget.note;
    if (note == null || note.content == _quillContent) return;
    _quillContent = note.content;
    final doc = Document.fromJson(note.doc);
    final quill = _quill;
    if (quill == null) {
      _quill = QuillController(
        document: doc,
        selection: TextSelection.collapsed(offset: doc.length - 1),
      );
      _shortcuts = RichShortcuts(_quill!);
    } else {
      final at = quill.selection.baseOffset.clamp(0, doc.length - 1);
      quill.document = doc;
      quill.updateSelection(
        TextSelection.collapsed(offset: at),
        ChangeSource.silent,
      );
    }
    _shortcuts!.listen();
    _quillSub?.cancel();
    _quillSub = _quill!.document.changes.listen((_) => _onRichEdit());
  }

  void _onRichEdit() {
    final note = widget.note;
    final quill = _quill;
    if (note == null || quill == null || !mounted) return;
    note.doc = quill.document.toDelta().toJson();
    _quillContent = note.content;
    _contentCtrl.content = note.content;
    _syncContent();
  }

  int get _wordCount {
    final text = (_usesRich && _quill != null
            ? _quill!.document.toPlainText()
            : _contentCtrl.text)
        .trim();
    return text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
  }

  void _setType(String type) {
    if (widget.note?.type == type) return;
    widget.onTypeChange(type);
  }

  void _setCurrency(String currency) {
    if (widget.note?.currency == currency) return;
    widget.onCurrencyChange(currency);
  }

  void _addOrUpdateEntry(MoneyEntry entry) {
    final note = widget.note;
    if (note == null) return;
    final list = note.amounts.toList();
    final idx = list.indexWhere((e) => e.id == entry.id);
    final isUpdate = idx >= 0;
    if (idx >= 0) {
      list[idx] = entry;
    } else {
      list.add(entry);
    }
    list.sort((a, b) => b.date.compareTo(a.date));
    widget.onAmountsChange(list);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isUpdate ? 'Entry updated' : 'Entry added'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _removeEntry(String entryId) {
    final note = widget.note;
    if (note == null) return;
    final index = note.amounts.indexWhere((e) => e.id == entryId);
    if (index == -1) return;
    final removed = note.amounts[index];
    final list = note.amounts.where((e) => e.id != entryId).toList();
    widget.onAmountsChange(list);
    // Delete fires without a dialog; one mis-tap must stay recoverable.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Entry deleted'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            final current = widget.note;
            if (!mounted || current?.id != note.id) return;
            if (current!.amounts.any((e) => e.id == removed.id)) return;
            widget.onAmountsChange(
              List<MoneyEntry>.of(current.amounts)
                ..insert(index.clamp(0, current.amounts.length), removed),
            );
          },
        ),
      ),
    );
  }

  /// Voice into the open note: a list gets tasks (with reminders), a note
  /// gets the words at the end.
  Future<void> _dictate() async {
    final note = widget.note;
    if (note == null) return;
    final isList = _isChecklistNote || note.type == 'todo';
    final result = await VoiceMemoSheet.show(
      context,
      appendTo: VoiceAppendTarget(
        note.title.trim().isEmpty ? 'this note' : note.title,
        isList: isList,
      ),
    );
    if (result == null || !mounted || widget.note?.id != note.id) return;
    final current = _contentCtrl.text;
    final String addition;
    if (isList) {
      if (result.tasks.isEmpty) return;
      addition = result.tasks.map((t) => '- [ ] $t').join('\n');
    } else {
      if (result.content.trim().isEmpty) return;
      addition = result.content.trim();
    }
    final String sep;
    if (current.trim().isEmpty) {
      sep = '';
    } else if (isList) {
      sep = current.endsWith('\n') ? '' : '\n';
    } else {
      sep = current.endsWith('\n\n')
          ? ''
          : current.endsWith('\n')
          ? '\n'
          : '\n\n';
    }
    final base = current.trim().isEmpty ? '' : current;
    _contentCtrl.text = '$base$sep$addition\n';
    _syncContent();
    for (final t in result.taskItems) {
      if (t.remindAt == null) continue;
      NotificationService.instance.scheduleTaskReminder(
        noteId: note.id,
        noteTitle: note.title,
        line: t.line,
        at: t.remindAt!,
      );
    }
  }

  void _syncContent() {
    // Rebuild so the word count and attachments refresh after programmatic
    // edits (toolbar, images, dictation), which change the controller but
    // not the widget.
    if (mounted) setState(() {});
    widget.onTitleChange(_titleCtrl.text);
    final content = _isFinanceNote ? _descCtrl.text : _contentCtrl.content;
    _lastSyncedContent = content;
    widget.onContentChange(content);
  }

  Future<void> _pickFromGallery() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        // Downscale in the picker on web: the result is embedded into the
        // note as a data URI (localStorage has a hard quota), so oversized
        // photos must never reach storage.
        maxWidth: kIsWeb ? 1600 : null,
        maxHeight: kIsWeb ? 1600 : null,
        imageQuality: kIsWeb ? 75 : null,
      );
      if (picked == null) return;
      await _saveAndInsert(picked);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _pickFromCamera() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: kIsWeb ? 1600 : null,
        maxHeight: kIsWeb ? 1600 : null,
        imageQuality: kIsWeb ? 75 : null,
      );
      if (picked == null) return;
      await _saveAndInsert(picked);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _saveAndInsert(XFile picked) async {
    final noteId = widget.note?.id;
    if (noteId == null) return;

    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      // Web persistence is localStorage-backed (~5 MB shared across all
      // keys); one large base64 blob can push every future save over quota.
      // 1 MB raw is ~1.4 MB as base64 — a deliberate safety ceiling.
      const webMaxImageBytes = 1 << 20;
      if (bytes.length > webMaxImageBytes) {
        _showError(
          'Image is too large for browser storage (${(bytes.length / 1024 / 1024).toStringAsFixed(1)} MB). '
          'Choose one under 1 MB.',
        );
        return;
      }
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'jpeg';
      final mime = ext == 'png' ? 'image/png' : 'image/jpeg';
      final dataUri = 'data:$mime;base64,${base64Encode(bytes)}';
      _contentCtrl.addImage(dataUri);
      _syncContent();
      // Do NOT add the data URI to imagePaths: the image line already
      // carries the full base64, and duplicating it doubles storage cost.
      return;
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory('${docsDir.path}/images/$noteId');
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }

    final imageId = generateId('img');
    final ext = picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
    final dest = File('${imagesDir.path}/$imageId.$ext');
    await File(picked.path).copy(dest.path);

    // Attached at the end of the note, shown under the text.
    _contentCtrl.addImage(dest.path);
    _syncContent();
    widget.onImageAdded(dest.path);

    // Run OCR on the saved image in the background (mobile only)
    if (!kIsWeb) {
      unawaited(_runOcr(dest.path));
    }
  }

  Future<void> _runOcr(String imagePath) async {
    if (!mounted || kIsWeb || _textRecognizer == null) return;
    final sourceNoteId = widget.note?.id;
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final result = await _textRecognizer.processImage(inputImage);
      if (!mounted) return;
      final text = result.text.trim();
      if (text.isNotEmpty) {
        // Count exactly what Append will insert (same filter), so the
        // snackbar number matches reality.
        final appendable = text
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.length > 2)
            .toList();
        if (appendable.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Extracted ${appendable.length} lines from image'),
              duration: const Duration(seconds: 6),
              action: SnackBarAction(
                label: 'Append',
                onPressed: () {
                  // Do not splice the scanned text into a different note if
                  // the user switched while the snackbar was up.
                  if (!mounted || widget.note?.id != sourceNoteId) return;
                  final current = _contentCtrl.text.trimRight();
                  final scanned = appendable.join('\n');
                  _contentCtrl.text = current.isEmpty
                      ? '$scanned\n'
                      : '$current\n\n$scanned\n';
                  _contentCtrl.selection = TextSelection.collapsed(
                    offset: _contentCtrl.text.length,
                  );
                  _syncContent();
                },
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not read text from the image: $e'),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Image error: $e')));
  }

  void _openImagePicker() {
    ImagePickerSheet.show(
      context,
      onGallery: _pickFromGallery,
      onCamera: _pickFromCamera,
    );
  }

  bool get _isFinanceNote => widget.note != null && isFinanceNote(widget.note!);

  @override
  Widget build(BuildContext context) {
    if (widget.note == null) return _emptyState();
    if (_usesRich) _syncQuill();

    return CallbackShortcuts(
      bindings: {
        SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
          _syncContent();
          widget.onSaveNow?.call();
        },
        SingleActivator(LogicalKeyboardKey.keyS, meta: true): () {
          _syncContent();
          widget.onSaveNow?.call();
        },
      },
      child: Container(
        color: context.colors.bg,
        child: Column(
          children: [
            _buildTitleBar(),
            if (_isFinanceNote) ...[
              _buildTagBar(),
              _buildFinanceContent(),
            ] else ...[
              if (widget.note != null) _buildTagBar(),
              Expanded(
                child: _isChecklistNote ? _buildChecklistPanel() : _buildBody(),
              ),
              // The toolbar (task line, image, word count) is for prose; a
              // list has nothing for it to do.
              if (!_isChecklistNote) ...[
                if (_formatOpen && _quill != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      _horizontalPad,
                      0,
                      _horizontalPad,
                      6,
                    ),
                    child: FormatBar(
                      controller: _quill!,
                      onIndentChanged: () {},
                    ),
                  ),
                EditorToolbar(
                  onAddTask: _insertTaskLine,
                  onImagePick: _openImagePicker,
                  onFormat: () => setState(() => _formatOpen = !_formatOpen),
                  formatOpen: _formatOpen,
                  wordCount: _wordCount,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTitleBar() {
    final note = widget.note;
    final isFinance = note != null && isFinanceNote(note);
    final isMobile = MediaQuery.of(context).size.width < 600;
    return Container(
      padding: EdgeInsets.fromLTRB(_horizontalPad, 14, _horizontalPad, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: _titleCtrl,
              focusNode: _titleFocus,
              onChanged: (_) => _syncContent(),
              style: _editorFont(
                display: true,
                fontSize: AppType.t22,
                fontWeight: FontWeight.w600,
                color: context.colors.fg,
                height: 1.2,
              ),
              decoration: InputDecoration(
                hintText: 'Note title...',
                hintStyle: TextStyle(color: context.colors.muted),
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (note != null) ...[
            if (widget.saveState != 'idle')
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 6),
                child: Text(
                  widget.saveState == 'saving' ? 'Saving…' : 'Saved',
                  style: TextStyle(
                    fontSize: AppType.t11,
                    color: context.colors.muted,
                  ),
                ),
              ),
            if (!isMobile) ...[
              const SizedBox(width: 8),
              _TypeDropdown(value: note.type, onChanged: _setType),
              if (isFinance) ...[
                const SizedBox(width: 8),
                _CurrencyDropdown(
                  value: note.currency ?? 'PHP',
                  onChanged: _setCurrency,
                ),
              ],
            ],
          ],
          // Dictate into this note or list.
          if (note != null && !isFinance && VoiceMemo.isSupported())
            IconButton(
              tooltip: 'Dictate',
              onPressed: _dictate,
              icon: Icon(
                Icons.mic_none_rounded,
                size: 20,
                color: context.colors.muted,
              ),
            ),
          if (note != null &&
              (widget.onArchive != null || widget.onTogglePin != null))
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_horiz,
                size: 20,
                color: context.colors.muted,
              ),
              tooltip: 'Note actions',
              position: PopupMenuPosition.under,
              onSelected: (action) {
                switch (action) {
                  case 'pin':
                    widget.onTogglePin?.call(note);
                  case 'archive':
                    widget.onArchive?.call(note);
                  case 'raw':
                    _showRawDialog();
                  case 'delete':
                    widget.onDelete?.call(note);
                  case 'type:text':
                    _setType('text');
                  case 'type:todo':
                    _setType('todo');
                  case 'type:expense':
                    _setType('expense');
                  case 'type:income':
                    _setType('income');
                  case 'currency:PHP':
                    _setCurrency('PHP');
                  case 'currency:USD':
                    _setCurrency('USD');
                  case 'currency:EUR':
                    _setCurrency('EUR');
                  case 'currency:GBP':
                    _setCurrency('GBP');
                  case 'currency:JPY':
                    _setCurrency('JPY');
                  case 'currency:INR':
                    _setCurrency('INR');
                }
              },
              itemBuilder: (_) {
                final isMobile2 = MediaQuery.of(context).size.width < 600;
                final items = <PopupMenuEntry<String>>[];
                items.add(
                  PopupMenuItem(
                    value: 'pin',
                    child: Row(
                      children: [
                        Icon(
                          note.isPinned
                              ? Icons.push_pin
                              : Icons.push_pin_outlined,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(note.isPinned ? 'Unpin' : 'Pin'),
                      ],
                    ),
                  ),
                );
                items.add(
                  PopupMenuItem(
                    value: 'archive',
                    child: Row(
                      children: [
                        const Icon(Icons.archive_outlined, size: 18),
                        const SizedBox(width: 8),
                        const Text('Archive'),
                      ],
                    ),
                  ),
                );
                if (note.type == 'todo') {
                  items.add(const PopupMenuDivider());
                  items.add(
                    const PopupMenuItem(
                      value: 'raw',
                      child: Row(
                        children: [
                          Icon(Icons.notes_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Edit as text'),
                        ],
                      ),
                    ),
                  );
                }
                if (isMobile2) {
                  items.add(const PopupMenuDivider());
                  items.add(
                    PopupMenuItem(
                      value: 'type:text',
                      child: Row(
                        children: [
                          const Icon(Icons.article_outlined, size: 18),
                          const SizedBox(width: 8),
                          Row(
                            children: [
                              Text(
                                'Type: ',
                                style: TextStyle(color: context.colors.muted),
                              ),
                              const Text('Text'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                  items.add(
                    PopupMenuItem(
                      value: 'type:todo',
                      child: Row(
                        children: [
                          Icon(
                            Icons.checklist_outlined,
                            size: 18,
                            color: context.colors.accent,
                          ),
                          const SizedBox(width: 8),
                          Row(
                            children: [
                              Text(
                                'Type: ',
                                style: TextStyle(color: context.colors.muted),
                              ),
                              const Text('Todo'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                  items.add(
                    PopupMenuItem(
                      value: 'type:expense',
                      child: Row(
                        children: [
                          Icon(
                            Icons.arrow_downward,
                            size: 18,
                            color: context.colors.destructive,
                          ),
                          const SizedBox(width: 8),
                          Row(
                            children: [
                              Text(
                                'Type: ',
                                style: TextStyle(color: context.colors.muted),
                              ),
                              const Text('Expense'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                  items.add(
                    PopupMenuItem(
                      value: 'type:income',
                      child: Row(
                        children: [
                          Icon(
                            Icons.arrow_upward,
                            size: 18,
                            color: context.colors.income,
                          ),
                          const SizedBox(width: 8),
                          Row(
                            children: [
                              Text(
                                'Type: ',
                                style: TextStyle(color: context.colors.muted),
                              ),
                              const Text('Income'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                  if (isFinance) {
                    items.add(const PopupMenuDivider());
                    for (final c in _CurrencyDropdown.currencies) {
                      items.add(
                        PopupMenuItem(
                          value: 'currency:$c',
                          child: Row(
                            children: [
                              const Icon(Icons.attach_money, size: 18),
                              const SizedBox(width: 8),
                              Row(
                                children: [
                                  Text(
                                    'Currency: ',
                                    style: TextStyle(
                                      color: context.colors.muted,
                                    ),
                                  ),
                                  Text(c),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                  }
                }
                items.add(const PopupMenuDivider());
                items.add(
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: context.colors.destructive,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Delete',
                          style: TextStyle(color: context.colors.destructive),
                        ),
                      ],
                    ),
                  ),
                );
                return items;
              },
            ),
          if (widget.onToggleContext != null)
            IconButton(
              onPressed: widget.onToggleContext,
              tooltip: widget.contextPanelOpen
                  ? 'Hide page details'
                  : 'Show page details',
              icon: Icon(
                widget.contextPanelOpen
                    ? Icons.view_sidebar
                    : Icons.view_sidebar_outlined,
                size: 19,
                color: widget.contextPanelOpen
                    ? context.colors.accent
                    : context.colors.muted,
              ),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  Widget _buildFinanceContent() {
    final note = widget.note;
    if (note == null) return const SizedBox.shrink();

    final sortedEntries = note.amounts.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final currencyCounts = <String, int>{};
    for (final entry in note.amounts) {
      final currency = entry.currency ?? note.currency ?? 'PHP';
      currencyCounts[currency] = (currencyCounts[currency] ?? 0) + 1;
    }
    final currency = currencyCounts.entries.fold<String>(
      note.currency ?? 'PHP',
      (current, entry) =>
          entry.value > (currencyCounts[current] ?? 0) ? entry.key : current,
    );
    // Entries excluded from the cards above because their currency differs
    // from the note's dominant currency — surfaced so totals stay honest.
    final excludedSpent = <String, int>{};
    final excludedCounts = <String, int>{};
    for (final entry in note.amounts) {
      final cur = entry.currency ?? note.currency ?? 'PHP';
      if (cur == currency) continue;
      excludedCounts[cur] = (excludedCounts[cur] ?? 0) + 1;
      if ((entry.type ?? note.type) == 'expense') {
        excludedSpent[cur] = (excludedSpent[cur] ?? 0) + entry.amount;
      }
    }
    final expenses = note.amounts
        .where(
          (e) =>
              (e.type ?? note.type) == 'expense' &&
              (e.currency ?? note.currency ?? 'PHP') == currency,
        )
        .toList();
    final incomes = note.amounts
        .where(
          (e) =>
              (e.type ?? note.type) == 'income' &&
              (e.currency ?? note.currency ?? 'PHP') == currency,
        )
        .toList();
    final totalExpenses = expenses.fold<int>(0, (s, e) => s + e.amount);
    final totalIncome = incomes.fold<int>(0, (s, e) => s + e.amount);
    final netAmount = totalIncome - totalExpenses;
    return Flexible(
      child: Container(
        margin: EdgeInsets.fromLTRB(_horizontalPad, 12, _horizontalPad, 0),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.colors.listBg,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: context.colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildFinanceDescription(),
                  if (note.amounts.isNotEmpty) ...[
                    _buildSummaryCards(
                      totalExpenses,
                      totalIncome,
                      netAmount,
                      currency,
                    ),
                    if (excludedCounts.isNotEmpty)
                      _buildExcludedCurrenciesRow(
                        excludedSpent,
                        excludedCounts,
                      ),
                    const SizedBox(height: 4),
                    Divider(
                      height: 1,
                      color: context.colors.border.withAlpha(100),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < sortedEntries.length; i++) ...[
                      if (i == 0 ||
                          sortedEntries[i - 1].date.year !=
                              sortedEntries[i].date.year ||
                          sortedEntries[i - 1].date.month !=
                              sortedEntries[i].date.month ||
                          sortedEntries[i - 1].date.day !=
                              sortedEntries[i].date.day)
                        Padding(
                          padding: EdgeInsets.only(
                            left: 16,
                            right: 16,
                            top: i == 0 ? 0 : 10,
                            bottom: 6,
                          ),
                          child: Text(
                            dayGroupLabel(sortedEntries[i].date).toUpperCase(),
                            style: TextStyle(
                              fontSize: AppType.t10,
                              fontFamily: context.colors.monoFontFamily,
                              color: context.colors.muted,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      if (i > 0 &&
                          sortedEntries[i - 1].date.year ==
                              sortedEntries[i].date.year &&
                          sortedEntries[i - 1].date.month ==
                              sortedEntries[i].date.month &&
                          sortedEntries[i - 1].date.day ==
                              sortedEntries[i].date.day)
                        const SizedBox(height: 8),
                      _buildTransactionItem(note, sortedEntries[i]),
                    ],
                    const SizedBox(height: 8),
                  ] else
                    _buildEmptyEntries(note),
                ],
              ),
            ),
            if (note.amounts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _buildAddEntryButton(note),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinanceDescription() {
    final note = widget.note;
    if (note == null) return const SizedBox.shrink();
    final c = context.colors;
    final prose = note.content;

    if (prose.trim().isEmpty && !_editingDescription) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Tooltip(
            message: 'Add a plain-text description',
            child: Semantics(
              label: 'Add description',
              button: true,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _descHover = true),
                onExit: (_) => setState(() => _descHover = false),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => _editingDescription = true);
                    _descFocus.requestFocus();
                  },
                  child: Text(
                    '+ Add description',
                    style: TextStyle(
                      fontSize: AppType.t12,
                      color: _descHover ? c.accent : c.muted,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: TextField(
        controller: _descCtrl,
        focusNode: _descFocus,
        maxLines: null,
        minLines: 1,
        keyboardType: TextInputType.multiline,
        autocorrect: false,
        enableSuggestions: false,
        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
        onChanged: (_) => _syncContent(),
        style: TextStyle(
          fontSize: AppType.t13_5,
          color: c.fg,
          fontWeight: FontWeight.w400,
          height: 1.45,
        ),
        decoration: InputDecoration.collapsed(
          hintText: 'Add a description',
          hintStyle: TextStyle(fontSize: AppType.t13_5, color: c.muted),
        ),
      ),
    );
  }

  Widget _buildExcludedCurrenciesRow(
    Map<String, int> excludedSpent,
    Map<String, int> excludedCounts,
  ) {
    final muted = context.colors.muted;
    final style = TextStyle(fontSize: AppType.t11, color: muted);
    final codes = excludedCounts.keys.toList()..sort();
    final spans = <InlineSpan>[];
    for (var i = 0; i < codes.length; i++) {
      final code = codes[i];
      final n = excludedCounts[code] ?? 0;
      if (i > 0) spans.add(TextSpan(text: ' · ', style: style));
      spans.add(currencySpan(code, style));
      spans.add(
        TextSpan(
          text:
              '${formatMinor(excludedSpent[code] ?? 0, code)} spent in $n $code ${n == 1 ? 'entry' : 'entries'}',
          style: style,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 12, color: muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: style,
                children: [
                  TextSpan(text: 'Excludes ', style: style),
                  ...spans,
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCards(
    int totalExpenses,
    int totalIncome,
    int netAmount,
    String currency,
  ) {
    final expenseColor = context.colors.destructive;
    final incomeColor = context.colors.income;
    final netColor = netAmount > 0
        ? incomeColor
        : netAmount < 0
        ? expenseColor
        : context.colors.muted;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _summaryCard(
                  'EXPENSES',
                  totalExpenses,
                  expenseColor,
                  currency,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _summaryCard(
                  'INCOME',
                  totalIncome,
                  incomeColor,
                  currency,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _summaryCard('NET', netAmount, netColor, currency),
        ],
      ),
    );
  }

  Widget _summaryCard(String label, int value, Color color, String currency) {
    // Neutral tile; only the number carries the colour (VISUAL-IDENTITY.md).
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: context.colors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppType.t11,
              fontWeight: FontWeight.w500,
              color: context.colors.muted,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: moneySpansSplit(
                  value,
                  currency,
                  TextStyle(
                    fontSize: AppType.t22,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionItem(Note note, MoneyEntry e) {
    final effectiveCurrency = e.currency ?? note.currency;
    final effectiveType = e.type ?? note.type;
    final c = context.colors;
    final amountColor = switch (effectiveType) {
      'income' => c.income,
      kTransfer => c.muted,
      _ => c.expense,
    };

    // Tap edits, swipe left deletes (with Undo): no pencil or × per row,
    // the same gestures as task rows (VISUAL-IDENTITY.md, "Rows").
    final row = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => EntrySheet.show(
          context,
          entry: e,
          onSave: _addOrUpdateEntry,
          onDelete: () => _removeEntry(e.id),
          currencySymbol: currencySymbol(effectiveCurrency),
          noteCurrency: note.currency,
          noteType: note.type,
          customCategories: widget.customCategories,
          recentCategories: widget.recentCategories,
          onCategoryUsed: widget.onCategoryUsed,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [
                Icon(categoryIcon(e.category), size: 20, color: c.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        e.category,
                        style: TextStyle(
                          fontSize: AppType.t15,
                          fontWeight: FontWeight.w500,
                          color: c.fg,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (e.note != null && e.note!.isNotEmpty)
                        Text(
                          e.note!,
                          style: TextStyle(
                            fontSize: AppType.t12,
                            color: c.muted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (e.isRecurring)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(Icons.loop, size: 12, color: c.muted),
                  ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          // Sign is the primary cue, colour secondary (05-D1 a11y).
                          TextSpan(
                            text: moneySign(effectiveType),
                            style: TextStyle(
                              fontSize: AppType.t15,
                              fontWeight: FontWeight.w600,
                              color: amountColor,
                            ),
                          ),
                          ...moneySpansSplit(
                            e.amount,
                            effectiveCurrency,
                            TextStyle(
                              fontSize: AppType.t15,
                              fontWeight: FontWeight.w600,
                              color: amountColor,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return SwipeRow(
      key: ValueKey('entry-${e.id}'),
      end: SwipeAction(
        icon: Icons.delete_outline,
        label: 'Delete',
        color: c.destructive,
        onCommit: () => _removeEntry(e.id),
      ),
      child: Semantics(
        button: true,
        label: 'Edit entry',
        child: LandGlow(landedKey: e.id, child: row),
      ),
    );
  }

  void _showEntrySheet(Note note) {
    EntrySheet.show(
      context,
      onSave: _addOrUpdateEntry,
      currencySymbol: currencySymbol(note.currency),
      noteCurrency: note.currency,
      noteType: note.type,
      customCategories: widget.customCategories,
      recentCategories: widget.recentCategories,
      onCategoryUsed: widget.onCategoryUsed,
    );
  }

  Widget _buildAddEntryButton(Note note) {
    return TextButton.icon(
      onPressed: () => _showEntrySheet(note),
      icon: const Icon(Icons.add, size: 16),
      label: const Text('Entry', style: TextStyle(fontSize: AppType.t13_5)),
      style: TextButton.styleFrom(
        foregroundColor: context.colors.accent,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(44, 44),
      ),
    );
  }

  Widget _buildEmptyEntries(Note note) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 28,
            color: context.colors.muted,
          ),
          const SizedBox(height: 10),
          Text(
            'Track money in and out',
            style: TextStyle(
              fontSize: AppType.t13_5,
              fontWeight: FontWeight.w600,
              color: context.colors.fg,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Add expenses and income here — totals update as you go.',
            style: TextStyle(
              fontSize: AppType.t12,
              color: context.colors.muted,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _showEntrySheet(note),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add your first expense'),
            style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
          ),
        ],
      ),
    );
  }

  // ---- Checklist helpers ----

  List<_ChecklistItem> _parseChecklist(String text) {
    final items = <_ChecklistItem>[];
    final lines = text.split('\n');
    for (int i = 0; i < lines.length; i++) {
      final m = RegExp(r'^\s*[-*+]\s+\[([ xX])\]\s+(.*)$').firstMatch(lines[i]);
      if (m != null) {
        items.add(
          _ChecklistItem(i, m.group(1)!.toLowerCase() == 'x', m.group(2) ?? ''),
        );
      }
    }
    return items;
  }

  void _toggleItem(int lineIndex, bool checked) {
    final lines = _contentCtrl.text.split('\n');
    final wasChecked = RegExp(r'\[[xX]\]').hasMatch(lines[lineIndex]);
    lines[lineIndex] = lines[lineIndex].replaceFirst(
      RegExp(r'\[[ xX]\]'),
      checked ? '[x]' : '[ ]',
    );
    _contentCtrl.text = lines.join('\n');
    if (wasChecked != checked) widget.onTaskToggled?.call(checked);
    _syncContent();
    setState(() {});
  }

  void _deleteItem(int lineIndex, {bool undoable = true}) {
    final lines = _contentCtrl.text.split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return;
    final removed = lines.removeAt(lineIndex);
    // The line that took its place: undo re-inserts before it, wherever it
    // has moved since (other deletes shift raw indexes).
    final anchor = lineIndex < lines.length ? lines[lineIndex] : null;
    _contentCtrl.text = lines.join('\n');
    _syncContent();
    setState(() {});
    if (!undoable) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Task deleted'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (!mounted) return;
            final current = _contentCtrl.text.split('\n');
            final at = anchor == null ? -1 : current.indexOf(anchor);
            final idx = at != -1 ? at : lineIndex.clamp(0, current.length);
            current.insert(idx, removed);
            _contentCtrl.text = current.join('\n');
            _syncContent();
            setState(() {});
          },
        ),
      ),
    );
  }

  void _addItem(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    // Content edited as text may not end in a newline; appending
    // straight on glued the new item to the last line ("- [ ] a- [ ] b").
    final current = _contentCtrl.text;
    final sep = current.isEmpty || current.endsWith('\n') ? '' : '\n';
    _contentCtrl.text = '$current$sep- [ ] $trimmed\n';
    _syncContent();
    setState(() {});
  }

  void _startEdit(int idx, String text) {
    _checklistEditIdx = idx;
    _checklistEditCtrl.text = text;
    _checklistEditFocus.requestFocus();
    setState(() {});
  }

  void _submitEdit(
    int lineIndex,
    int visualIndex, {
    bool addNext = false,
    String originalText = '',
  }) {
    final text = _checklistEditCtrl.text.trim();
    if (text.isEmpty) {
      // Clearing a just-made blank row is nothing worth an Undo; clearing a
      // real task deletes it, so that one keeps its Undo.
      if (visualIndex > 0) {
        _deleteItem(lineIndex, undoable: originalText.trim().isNotEmpty);
      }
      _checklistEditIdx = null;
      setState(() {});
      return;
    }
    final lines = _contentCtrl.text.split('\n');
    final m = RegExp(
      r'^(\s*[-*+]\s+\[[ xX]\]\s+).*$',
    ).firstMatch(lines[lineIndex]);
    if (m != null) lines[lineIndex] = '${m.group(1)}$text';
    if (!addNext) {
      _contentCtrl.text = lines.join('\n');
      _syncContent();
      _checklistEditIdx = null;
      setState(() {});
      return;
    }
    lines.insert(lineIndex + 1, '- [ ] ');
    _contentCtrl.text = lines.join('\n');
    _syncContent();
    _checklistEditIdx = visualIndex + 1;
    _checklistEditCtrl.text = '';
    _checklistEditFocus.requestFocus();
    setState(() {});
  }

  /// A list as a list: open tasks, then a quiet "Add a task" line, then
  /// done ones folded under "Completed". Rows share the TaskRow vocabulary
  /// with Home and the Tasks view; delete is a swipe (or long-press /
  /// right-click) with Undo, not an × on every line.
  Widget _buildChecklistPanel() {
    final items = _parseChecklist(_contentCtrl.text);
    final indexed = [for (var i = 0; i < items.length; i++) (i, items[i])];
    final open = indexed.where((e) => !e.$2.checked).toList();
    final done = indexed.where((e) => e.$2.checked).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            _horizontalPad - 12,
            8,
            _horizontalPad,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            for (final (i, item) in open) _buildChecklistRow(item, i),
            TaskAddRow(
              // Keyed: as tasks are added above it, its index shifts; without
              // a key the row (and its focus) was rebuilt after every add.
              key: const ValueKey('checklist-add'),
              controller: _checklistAddCtrl,
              focusNode: _checklistAddFocus,
              hint: items.isEmpty ? 'Add your first task' : 'Add a task',
              autofocus: items.isEmpty,
              onSubmit: _addItem,
            ),
            if (done.isNotEmpty) ...[
              const SizedBox(height: 16),
              TaskCompletedToggle(
                count: done.length,
                names: [
                  for (final (_, item) in done.reversed)
                    stripInlineMarkdown(item.text),
                ],
                expanded: _showCompleted,
                onToggle: () =>
                    setState(() => _showCompleted = !_showCompleted),
              ),
              if (_showCompleted)
                for (final (i, item) in done) _buildChecklistRow(item, i),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChecklistRow(_ChecklistItem item, int index) {
    final c = context.colors;
    final editing = _checklistEditIdx == index;
    final text = stripInlineMarkdown(item.text);
    final row = TaskRow(
      done: item.checked,
      onToggle: () => _toggleItem(item.lineIndex, !item.checked),
      text: text,
      onTap: editing ? null : () => _startEdit(index, item.text),
      onLongPress: () => _confirmDeleteItem(item),
      label: editing
          ? TextField(
              controller: _checklistEditCtrl,
              focusNode: _checklistEditFocus,
              style: taskTextStyle(context, done: item.checked),
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
              ),
              onSubmitted: (_) => _submitEdit(
                item.lineIndex,
                index,
                addNext: true,
                originalText: item.text,
              ),
              onTapOutside: (_) =>
                  _submitEdit(item.lineIndex, index, originalText: item.text),
            )
          : null,
    );
    if (editing) return row;
    // The app's one swipe feel: right ticks (or unticks), left deletes with
    // Undo.
    return SwipeRow(
      key: ValueKey('task-${item.lineIndex}-${item.text}'),
      start: SwipeAction(
        icon: item.checked ? Icons.undo_rounded : Icons.check_rounded,
        label: item.checked ? 'Not done' : 'Done',
        color: c.accent,
        onCommit: () => _toggleItem(item.lineIndex, !item.checked),
      ),
      end: SwipeAction(
        icon: Icons.delete_outline,
        label: 'Delete',
        color: c.destructive,
        onCommit: () => _deleteItem(item.lineIndex),
      ),
      child: row,
    );
  }

  /// Long-press / right-click: the explicit path to delete (swipe is the
  /// fast one).
  Future<void> _confirmDeleteItem(_ChecklistItem item) async {
    final c = context.colors;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: c.surface,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit'),
              onTap: () => Navigator.pop(sheet, 'edit'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: c.destructive),
              title: Text('Delete', style: TextStyle(color: c.destructive)),
              onTap: () => Navigator.pop(sheet, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'delete') {
      _deleteItem(item.lineIndex);
    } else if (choice == 'edit') {
      final items = _parseChecklist(_contentCtrl.text);
      final index = items.indexWhere((e) => e.lineIndex == item.lineIndex);
      if (index != -1) _startEdit(index, item.text);
    }
  }

  Future<void> _showRawDialog() async {
    final c = context.colors;
    final ctrl = TextEditingController(text: _contentCtrl.text);
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.panel),
        ),
        title: Text(
          'Edit as text',
          style: TextStyle(
            fontSize: AppType.t13_5,
            fontWeight: FontWeight.w600,
            color: c.fg,
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.sizeOf(context).height * 0.4,
          child: TextField(
            controller: ctrl,
            maxLines: null,
            expands: true,
            style: GoogleFonts.jetBrainsMono(
              fontSize: AppType.t12,
              color: c.fg,
              height: 1.5,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: c.bg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.card),
                borderSide: BorderSide(color: c.border),
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: c.muted)),
          ),
          TextButton(
            onPressed: () {
              _contentCtrl.text = ctrl.text;
              _syncContent();
              setState(() {});
              Navigator.pop(context);
            },
            child: Text('Save', style: TextStyle(color: c.accent)),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Widget _buildTagBar() {
    final tags = widget.note?.tags ?? [];
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(_horizontalPad, 0, _horizontalPad, 8),
      // Full width so the chips line up under the left-aligned title; a
      // shrink-wrapped Wrap was centered by the parent Column.
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.start,
          spacing: 4,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ...tags.map(
              (t) => InkWell(
                onTap: () => _removeTag(t),
                borderRadius: BorderRadius.circular(AppRadius.chip),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.tagBg,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '#$t',
                        style: TextStyle(
                          fontSize: AppType.t12,
                          fontWeight: FontWeight.w400,
                          color: c.tagFg,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.close, size: 12, color: c.tagFg),
                    ],
                  ),
                ),
              ),
            ),
            if (_addingTag)
              IntrinsicWidth(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 80),
                  child: TextField(
                    controller: _newTagCtrl,
                    focusNode: _newTagFocus,
                    autofocus: true,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      hintText: 'tag',
                      hintStyle: TextStyle(
                        fontSize: AppType.t12,
                        color: c.muted,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                        borderSide: BorderSide(color: c.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                        borderSide: BorderSide(color: c.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                        borderSide: BorderSide(color: c.accent),
                      ),
                    ),
                    style: TextStyle(fontSize: AppType.t12, color: c.fg),
                    onSubmitted: _submitTag,
                    onEditingComplete: () => _submitTag(_newTagCtrl.text),
                    onTapOutside: (_) {
                      if (_newTagCtrl.text.trim().isEmpty) {
                        setState(() => _addingTag = false);
                      }
                    },
                  ),
                ),
              )
            else
              InkWell(
                onTap: () {
                  setState(() => _addingTag = true);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _newTagFocus.requestFocus();
                  });
                },
                borderRadius: BorderRadius.circular(AppRadius.chip),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: c.border),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 12, color: c.muted),
                      const SizedBox(width: 4),
                      Text(
                        'tag',
                        style: TextStyle(fontSize: AppType.t12, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _submitTag(String value) {
    final tag = value.trim().replaceAll(RegExp(r'\s+'), '-');
    if (tag.isEmpty) {
      setState(() {
        _addingTag = false;
        _newTagCtrl.clear();
      });
      return;
    }
    final current = List<String>.from(widget.note?.tags ?? const []);
    if (current.contains(tag)) {
      setState(() {
        _addingTag = false;
        _newTagCtrl.clear();
      });
      return;
    }
    current.add(tag);
    widget.onTagsChange(current);
    setState(() {
      _newTagCtrl.clear();
    });
  }

  void _removeTag(String tag) {
    final current = List<String>.from(widget.note?.tags ?? const []);
    current.remove(tag);
    widget.onTagsChange(current);
  }

  Widget _buildBody() {
    final horizontalPad = _horizontalPad;
    final c = context.colors;
    final bodyStyle = _editorFont(
      fontSize: AppType.t15,
      fontWeight: FontWeight.w400,
      color: c.fg,
      height: 1.6,
    );
    // One plain column, 640 wide at most, lined up with the title: the
    // text, then the note's images. No overlays or styled spans, so nothing
    // shifts while typing.
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 640 + horizontalPad * 2),
        child: Padding(
          padding: EdgeInsets.fromLTRB(horizontalPad, 16, horizontalPad, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: RichBody(
                  controller: _quill!,
                  focusNode: _contentFocus,
                  scrollController: _bodyScroll,
                  bodyStyle: bodyStyle,
                ),
              ),
              if (_contentCtrl.images.isNotEmpty) _buildAttachments(),
            ],
          ),
        ),
      ),
    );
  }

  /// The note's images as a row of thumbnails under the text. Tap one to
  /// see it whole, or to remove it.
  Widget _buildAttachments() {
    final sources = [
      for (final line in _contentCtrl.images) imageSource(line) ?? '',
    ];
    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: sources.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) => Semantics(
          button: true,
          label: 'Image ${i + 1} of ${sources.length}',
          child: GestureDetector(
            onTap: () => _openImage(i, sources[i]),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: SizedBox(
                width: 76,
                height: 76,
                child: _noteImage(sources[i], fit: BoxFit.cover, cacheWidth: 228),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A stored image: a web data URI or a file on this device.
  Widget _noteImage(String src, {BoxFit fit = BoxFit.contain, int? cacheWidth}) {
    Widget broken() => ColoredBox(
      color: context.colors.listBg,
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: context.colors.muted,
          size: 20,
        ),
      ),
    );
    if (src.startsWith('data:image/')) {
      final comma = src.indexOf(',');
      try {
        return Image.memory(
          base64Decode(src.substring(comma + 1)),
          fit: fit,
          cacheWidth: cacheWidth,
          errorBuilder: (_, __, ___) => broken(),
        );
      } catch (_) {
        return broken();
      }
    }
    if (kIsWeb) return broken();
    final path = src.startsWith('file://') ? Uri.parse(src).toFilePath() : src;
    final file = File(path);
    if (!file.existsSync()) return broken();
    return Image.file(
      file,
      fit: fit,
      cacheWidth: cacheWidth,
      errorBuilder: (_, __, ___) => broken(),
    );
  }

  Future<void> _openImage(int index, String src) async {
    final c = context.colors;
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialog) => Dialog(
        backgroundColor: c.surface,
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.panel),
                ),
                child: InteractiveViewer(child: _noteImage(src, cacheWidth: 1600)),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog, true),
                  child: Text('Remove', style: TextStyle(color: c.destructive)),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  child: Text('Close', style: TextStyle(color: c.fg)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (remove != true || !mounted) return;
    final line = _contentCtrl.images[index];
    _contentCtrl.removeImage(index);
    _syncContent();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Image removed'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (!mounted) return;
            _contentCtrl.images.insert(
              index.clamp(0, _contentCtrl.images.length),
              line,
            );
            _syncContent();
          },
        ),
      ),
    );
  }

  /// Starts a task line (`- [ ] `) where the caret is: on its own line, so
  /// Home and Tasks pick it up.
  void _insertTaskLine() {
    final quill = _quill;
    if (_usesRich && quill != null) {
      final current = quill.getSelectionStyle().attributes[Attribute.list.key];
      quill.formatSelection(
        current?.value == Attribute.unchecked.value ||
                current?.value == Attribute.checked.value
            ? Attribute.clone(Attribute.list, null)
            : Attribute.unchecked,
      );
      _contentFocus.requestFocus();
      return;
    }
    final text = _contentCtrl.text;
    final sel = _contentCtrl.selection;
    final at = sel.isValid && sel.start >= 0 ? sel.start : text.length;
    final lineStart = at == 0 ? 0 : text.lastIndexOf('\n', at - 1) + 1;
    final onEmptyLine = text.substring(lineStart, at).trim().isEmpty;
    final insert = onEmptyLine ? '- [ ] ' : '\n- [ ] ';
    final from = onEmptyLine ? lineStart : at;
    _contentCtrl.value = TextEditingValue(
      text: text.substring(0, from) + insert + text.substring(at),
      selection: TextSelection.collapsed(offset: from + insert.length),
    );
    _syncContent();
    _contentFocus.requestFocus();
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.article_outlined,
            size: 36,
            color: context.colors.muted.withAlpha(64),
          ),
          const SizedBox(height: 12),
          Text(
            'Nothing here yet',
            style: _editorFont(
              display: true,
              fontSize: AppType.t22,
              fontWeight: FontWeight.w500,
              color: context.colors.muted.withAlpha(100),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Ctrl+N \u2014 new note',
            style: TextStyle(
              fontSize: AppType.t11,
              fontFamily: context.colors.monoFontFamily,
              color: context.colors.muted.withAlpha(80),
              letterSpacing: 0.06,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistItem {
  final int lineIndex;
  final bool checked;
  final String text;
  const _ChecklistItem(this.lineIndex, this.checked, this.text);
}

class _TypeDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _TypeDropdown({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isFinance = value == 'expense' || value == 'income';
    final isTodo = value == 'todo';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: isFinance
            ? context.colors.accentDim
            : isTodo
            ? context.colors.accentDim
            : context.colors.listBg,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(
          color: isFinance
              ? context.colors.accent
              : isTodo
              ? context.colors.accent
              : context.colors.border,
        ),
      ),
      child: PopupMenuButton<String>(
        tooltip: 'Note type',
        onSelected: onChanged,
        position: PopupMenuPosition.under,
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'text', child: Text('Text')),
          PopupMenuItem(value: 'todo', child: Text('Todo')),
          PopupMenuItem(value: 'expense', child: Text('Expense')),
          PopupMenuItem(value: 'income', child: Text('Income')),
        ],
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _label(value),
              style: TextStyle(
                fontSize: AppType.t12,
                fontWeight: FontWeight.w500,
                color: isFinance || isTodo
                    ? context.colors.accent
                    : context.colors.muted,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: isFinance || isTodo
                  ? context.colors.accent
                  : context.colors.muted,
            ),
          ],
        ),
      ),
    );
  }

  String _label(String v) {
    switch (v) {
      case 'todo':
        return 'Todo';
      case 'expense':
        return 'Expense';
      case 'income':
        return 'Income';
      default:
        return 'Text';
    }
  }
}

class _CurrencyDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _CurrencyDropdown({required this.value, required this.onChanged});

  static const currencies = ['PHP', 'USD', 'EUR', 'GBP', 'JPY', 'INR'];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: context.colors.listBg,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: context.colors.border),
      ),
      child: PopupMenuButton<String>(
        tooltip: 'Currency',
        onSelected: onChanged,
        position: PopupMenuPosition.under,
        itemBuilder: (_) => currencies
            .map(
              (code) => PopupMenuItem(
                value: code,
                child: Text.rich(
                  TextSpan(
                    children: [
                      currencySpan(code, null),
                      const TextSpan(text: ' '),
                      TextSpan(text: code),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: AppType.t12,
                  fontWeight: FontWeight.w500,
                  color: context.colors.fg,
                ),
                children: [
                  currencySpan(value, null),
                  const TextSpan(text: ' '),
                  TextSpan(text: value),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 16, color: context.colors.muted),
          ],
        ),
      ),
    );
  }
}
