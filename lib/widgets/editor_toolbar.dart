import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';

/// The note's one row under the text: "Aa" (the format row), a task, an
/// image, and the word count. Fixed height; the format row opens as its
/// own fixed row above this one, never over the text.
class EditorToolbar extends StatelessWidget {
  final VoidCallback onAddTask;
  final VoidCallback? onImagePick;
  final VoidCallback? onFormat;
  final bool formatOpen;
  final int wordCount;

  const EditorToolbar({
    super.key,
    required this.onAddTask,
    required this.wordCount,
    this.onImagePick,
    this.onFormat,
    this.formatOpen = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile = MediaQuery.of(context).size.width < 1024;
    final horizontalPad = isMobile ? 20.0 : 32.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 12),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(AppRadius.panel),
          border: Border.all(color: c.border.withAlpha(100)),
        ),
        child: Row(
          children: [
            const SizedBox(width: 4),
            if (onFormat != null)
              Tooltip(
                message: formatOpen ? 'Hide formatting' : 'Formatting',
                child: InkWell(
                  canRequestFocus: false,
                  onTap: onFormat,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    child: Text(
                      'Aa',
                      style: TextStyle(
                        fontSize: AppType.t15,
                        fontWeight: FontWeight.w600,
                        color: formatOpen ? c.accent : c.muted,
                      ),
                    ),
                  ),
                ),
              ),
            _button(
              context,
              Icons.check_circle_outline_rounded,
              'Task',
              onAddTask,
            ),
            if (onImagePick != null)
              _button(
                context,
                Icons.add_photo_alternate_outlined,
                'Image',
                onImagePick!,
              ),
            const Spacer(),
            Semantics(
              label: '$wordCount ${wordCount == 1 ? 'word' : 'words'}',
              excludeSemantics: true,
              child: Text(
                '$wordCount w',
                style: TextStyle(
                  fontSize: AppType.t11,
                  fontFamily: c.monoFontFamily,
                  color: c.muted,
                  letterSpacing: 0.04,
                ),
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }

  Widget _button(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    final c = context.colors;
    return Tooltip(
      message: label == 'Task' ? 'Add a task line' : 'Attach an image',
      child: InkWell(
        canRequestFocus: false,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: c.muted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(fontSize: AppType.t13_5, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
