import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import 'task_row.dart';

/// The note body: rich text that looks like the rest of Typed.
///
/// Plain typing by default. Formatting is there for those who want it:
/// typed shortcuts at the start of a line ([RichShortcuts]), Bold / Italic
/// / Strikethrough in the selection menu, and the "Aa" row ([FormatBar]).
/// Nothing overlays the text and no marks are ever shown or hidden, so
/// lines never jump while typing.
class RichBody extends StatelessWidget {
  final QuillController controller;
  final FocusNode focusNode;
  final ScrollController scrollController;
  final TextStyle bodyStyle;

  const RichBody({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.scrollController,
    required this.bodyStyle,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return QuillEditor(
      controller: controller,
      focusNode: focusNode,
      scrollController: scrollController,
      config: QuillEditorConfig(
        placeholder: 'Start writing…',
        padding: const EdgeInsets.only(bottom: 16),
        expands: true,
        textCapitalization: TextCapitalization.sentences,
        customStyles: richStyles(context, bodyStyle),
        embedBuilders: const [DividerEmbed()],
        textSpanBuilder: _doneLineSpan,
        customLeadingBlockBuilder: _taskLeading,
        contextMenuBuilder: (context, state) {
          final selection = controller.selection;
          final items = [
            ...state.contextMenuButtonItems,
            if (!selection.isCollapsed)
              for (final (label, attr) in [
                ('Bold', Attribute.bold),
                ('Italic', Attribute.italic),
                ('Strikethrough', Attribute.strikeThrough),
              ])
                ContextMenuButtonItem(
                  label: label,
                  onPressed: () {
                    toggleInline(controller, attr);
                    state.hideToolbar();
                  },
                ),
          ];
          return AdaptiveTextSelectionToolbar.buttonItems(
            buttonItems: items,
            anchors: state.contextMenuAnchors,
          );
        },
        textSelectionThemeData: TextSelectionThemeData(
          cursorColor: c.fg,
          selectionColor: c.accent.withValues(alpha: 0.3),
          selectionHandleColor: c.accent,
        ),
      ),
    );
  }

  /// A task in a note ticks like a task anywhere else in Typed.
  static Widget? _taskLeading(Node node, LeadingConfig config) {
    final a = config.attribute;
    if (a != Attribute.checked && a != Attribute.unchecked) return null;
    return Padding(
      padding: const EdgeInsets.only(right: 8, top: 1),
      child: Align(
        alignment: Alignment.topLeft,
        child: TaskCheck(
          done: config.value,
          size: 20,
          onTap: () => config.onCheckboxTap(!config.value),
        ),
      ),
    );
  }

  /// Done tasks read as done: muted and struck through.
  static InlineSpan _doneLineSpan(
    BuildContext context,
    Node node,
    int nodeOffset,
    String text,
    TextStyle? style,
    GestureRecognizer? recognizer,
  ) {
    final line = node.parent;
    final done =
        line is Line &&
        line.style.attributes[Attribute.list.key]?.value ==
            Attribute.checked.value;
    return TextSpan(
      text: text,
      style: done
          ? (style ?? const TextStyle()).copyWith(
              color: context.colors.muted,
              decoration: TextDecoration.lineThrough,
            )
          : style,
      recognizer: recognizer,
    );
  }
}

/// Quill's styles in Typed's type scale: body at [body], two heading sizes
/// (a third reads as the second), quotes with a quiet bar, the one
/// highlight in the accent.
DefaultStyles richStyles(BuildContext context, TextStyle body) {
  final c = context.colors;
  final base = DefaultStyles.getInstance(context);
  const none = HorizontalSpacing(0, 0);
  const tight = VerticalSpacing(0, 0);
  DefaultTextBlockStyle block(TextStyle style, VerticalSpacing around) =>
      DefaultTextBlockStyle(style, none, around, tight, null);
  final heading = body.copyWith(
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    height: 1.3,
  );
  return base.merge(
    DefaultStyles(
      paragraph: block(body, tight),
      h1: block(
        heading.copyWith(fontSize: AppType.t22),
        const VerticalSpacing(14, 4),
      ),
      h2: block(
        heading.copyWith(fontSize: AppType.t15 * 1.15),
        const VerticalSpacing(10, 2),
      ),
      h3: block(
        heading.copyWith(fontSize: AppType.t15 * 1.15),
        const VerticalSpacing(10, 2),
      ),
      placeHolder: block(body.copyWith(color: c.muted), tight),
      lists: DefaultListBlockStyle(body, none, tight, tight, null, null),
      quote: DefaultTextBlockStyle(
        body.copyWith(color: c.muted),
        const HorizontalSpacing(0, 0),
        const VerticalSpacing(4, 4),
        tight,
        BoxDecoration(
          border: Border(left: BorderSide(color: c.border, width: 3)),
        ),
      ),
      leading: block(body.copyWith(color: c.muted), tight),
      bold: const TextStyle(fontWeight: FontWeight.w700),
      italic: const TextStyle(fontStyle: FontStyle.italic),
      underline: const TextStyle(decoration: TextDecoration.underline),
      strikeThrough: const TextStyle(decoration: TextDecoration.lineThrough),
      palette: {kHighlight: c.accent.withValues(alpha: 0.28)},
    ),
  );
}

/// The one highlight, by name: its colour follows the theme.
const kHighlight = 'highlight';

/// Bold, italic and the rest: on for the selection, or off when it is
/// already all on.
void toggleInline(QuillController controller, Attribute attr) {
  final on = controller.getSelectionStyle().attributes.containsKey(attr.key);
  controller.formatSelection(on ? Attribute.clone(attr, null) : attr);
}

/// Line formats (list kinds, headings, quote): set, or cleared when the
/// line already has it.
void toggleLine(QuillController controller, Attribute attr) {
  final current = controller.getSelectionStyle().attributes[attr.key];
  controller.formatSelection(
    current?.value == attr.value ? Attribute.clone(attr, null) : attr,
  );
}

/// A thin rule across the note.
class DividerEmbed extends EmbedBuilder {
  const DividerEmbed();

  static const type = 'divider';

  @override
  String get key => type;

  @override
  String toPlainText(Embed node) => '---';

  @override
  Widget build(BuildContext context, EmbedContext embedContext) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Divider(height: 1, thickness: 1, color: context.colors.border),
  );
}

/// Puts a divider on its own line at the caret.
void insertDivider(QuillController controller) {
  final at = controller.selection.baseOffset.clamp(
    0,
    controller.document.length - 1,
  );
  controller.replaceText(
    at,
    controller.selection.extentOffset - controller.selection.baseOffset,
    const BlockEmbed(DividerEmbed.type, 'hr'),
    TextSelection.collapsed(offset: at + 1),
  );
}

/// Typing a marker and a space at the start of a line formats the line,
/// as in Apple Notes or Notion: `- ` a bullet, `1. ` numbers, `[] ` a
/// task, `# ` / `## ` a heading, `> ` a quote. Works with on-screen
/// keyboards, which send text, not key presses.
class RichShortcuts {
  RichShortcuts(this.controller);

  final QuillController controller;
  StreamSubscription<DocChange>? _sub;

  static final Map<String, Attribute> markers = {
    '-': Attribute.ul,
    '*': Attribute.ul,
    '•': Attribute.ul,
    '1.': Attribute.ol,
    '1)': Attribute.ol,
    '[]': Attribute.unchecked,
    '[ ]': Attribute.unchecked,
    '[x]': Attribute.checked,
    '#': Attribute.h1,
    '##': Attribute.h2,
    '###': Attribute.h2,
    '>': Attribute.blockQuote,
  };

  /// Starts watching [controller]'s current document. Call again after
  /// the document is replaced.
  void listen() {
    _sub?.cancel();
    _sub = controller.document.changes.listen(_onChange);
  }

  void dispose() => _sub?.cancel();

  void _onChange(DocChange change) {
    if (change.source != ChangeSource.local) return;
    final ops = change.change.toList();
    final typedSpace = ops.any((o) => o.isInsert && o.data == ' ');
    if (!typedSpace) return;
    apply();
  }

  /// Formats the caret's line if it starts with a marker and a space.
  /// Returns whether it did.
  bool apply() {
    final sel = controller.selection;
    if (!sel.isValid || !sel.isCollapsed) return false;
    final child = controller.document.queryChild(sel.baseOffset);
    final line = child.node;
    if (line is! Line) return false;
    if (line.style.attributes.keys.any(
      (k) =>
          k == Attribute.list.key ||
          k == Attribute.header.key ||
          k == Attribute.blockQuote.key,
    )) {
      return false;
    }
    final start = line.documentOffset;
    final typed = controller.document.getPlainText(
      start,
      sel.baseOffset - start,
    );
    if (!typed.endsWith(' ')) return false;
    final attr = markers[typed.substring(0, typed.length - 1)];
    if (attr == null) return false;
    controller
      ..replaceText(
        start,
        typed.length,
        '',
        TextSelection.collapsed(offset: start),
      )
      ..formatText(start, 0, attr);
    return true;
  }
}

/// The "Aa" row: everything beyond plain typing, one tap each, in a fixed
/// row above the note's toolbar (it never covers the text).
class FormatBar extends StatelessWidget {
  final QuillController controller;
  final VoidCallback onIndentChanged;

  const FormatBar({
    super.key,
    required this.controller,
    required this.onIndentChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final attrs = controller.getSelectionStyle().attributes;
        bool line(Attribute a) => attrs[a.key]?.value == a.value;
        bool inline(Attribute a) => attrs.containsKey(a.key);
        final keys = <Widget>[
          _FormatKey(
            label: 'Heading',
            text: 'H1',
            on: line(Attribute.h1),
            onTap: () => toggleLine(controller, Attribute.h1),
          ),
          _FormatKey(
            label: 'Subheading',
            text: 'H2',
            on: line(Attribute.h2),
            onTap: () => toggleLine(controller, Attribute.h2),
          ),
          _FormatKey(
            label: 'Bold',
            icon: Icons.format_bold_rounded,
            on: inline(Attribute.bold),
            onTap: () => toggleInline(controller, Attribute.bold),
          ),
          _FormatKey(
            label: 'Italic',
            icon: Icons.format_italic_rounded,
            on: inline(Attribute.italic),
            onTap: () => toggleInline(controller, Attribute.italic),
          ),
          _FormatKey(
            label: 'Underline',
            icon: Icons.format_underline_rounded,
            on: inline(Attribute.underline),
            onTap: () => toggleInline(controller, Attribute.underline),
          ),
          _FormatKey(
            label: 'Strikethrough',
            icon: Icons.format_strikethrough_rounded,
            on: inline(Attribute.strikeThrough),
            onTap: () => toggleInline(controller, Attribute.strikeThrough),
          ),
          _FormatKey(
            label: 'Highlight',
            icon: Icons.border_color_outlined,
            on: attrs[Attribute.background.key]?.value == kHighlight,
            onTap: () => toggleInline(
              controller,
              const BackgroundAttribute(kHighlight),
            ),
          ),
          _FormatKey(
            label: 'Checklist',
            icon: Icons.check_circle_outline_rounded,
            on: line(Attribute.unchecked) || line(Attribute.checked),
            onTap: () => toggleLine(
              controller,
              line(Attribute.checked) ? Attribute.checked : Attribute.unchecked,
            ),
          ),
          _FormatKey(
            label: 'Bullets',
            icon: Icons.format_list_bulleted_rounded,
            on: line(Attribute.ul),
            onTap: () => toggleLine(controller, Attribute.ul),
          ),
          _FormatKey(
            label: 'Numbers',
            icon: Icons.format_list_numbered_rounded,
            on: line(Attribute.ol),
            onTap: () => toggleLine(controller, Attribute.ol),
          ),
          _FormatKey(
            label: 'Quote',
            icon: Icons.format_quote_rounded,
            on: inline(Attribute.blockQuote),
            onTap: () => toggleLine(controller, Attribute.blockQuote),
          ),
          _FormatKey(
            label: 'Divider',
            icon: Icons.horizontal_rule_rounded,
            onTap: () => insertDivider(controller),
          ),
          _FormatKey(
            label: 'Outdent',
            icon: Icons.format_indent_decrease_rounded,
            onTap: () {
              controller.indentSelection(false);
              onIndentChanged();
            },
          ),
          _FormatKey(
            label: 'Indent',
            icon: Icons.format_indent_increase_rounded,
            onTap: () {
              controller.indentSelection(true);
              onIndentChanged();
            },
          ),
        ];
        return SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            children: keys,
          ),
        );
      },
    );
  }
}

class _FormatKey extends StatelessWidget {
  final String label;
  final IconData? icon;
  final String? text;
  final bool on;
  final VoidCallback onTap;

  const _FormatKey({
    required this.label,
    required this.onTap,
    this.icon,
    this.text,
    this.on = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = on ? c.accent : c.fg;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Semantics(
        button: true,
        toggled: on,
        child: Tooltip(
          message: label,
          child: InkWell(
            // Keep the caret and keyboard where they are.
            canRequestFocus: false,
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Container(
              width: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? c.accent.withValues(alpha: 0.14) : null,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: icon != null
                  ? Icon(icon, size: 20, color: color)
                  : Text(
                      text!,
                      style: TextStyle(
                        fontSize: AppType.t13_5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
