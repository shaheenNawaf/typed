import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';

/// The note's one row under the text: start a task line, attach an image,
/// and the word count. Fixed height, nothing that expands, so the page
/// above it never moves.
class EditorToolbar extends StatelessWidget {
  final VoidCallback onAddTask;
  final VoidCallback? onImagePick;
  final int wordCount;

  const EditorToolbar({
    super.key,
    required this.onAddTask,
    required this.wordCount,
    this.onImagePick,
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
            _button(
              context,
              Icons.check_box_outlined,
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
