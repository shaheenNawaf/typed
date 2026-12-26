import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';

/// A quiet single-choice row: plain words, the chosen one in ink on a soft
/// pill. Replaces the boxed segmented controls on the calm surfaces.
class QuietChoice extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final Map<String, String> options;

  /// The smallest height of one choice; 0 keeps the compact row.
  final double minHeight;

  const QuietChoice({
    super.key,
    required this.value,
    required this.onChanged,
    required this.options,
    this.minHeight = 0,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final e in options.entries)
          Semantics(
            button: true,
            selected: e.key == value,
            child: InkWell(
              onTap: () => onChanged(e.key),
              borderRadius: BorderRadius.circular(minHeight > 0 ? 22 : 18),
              child: AnimatedContainer(
                duration: AppMotion.duration(context, AppMotion.base),
                curve: AppMotion.decelerate,
                constraints: BoxConstraints(minHeight: minHeight),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: e.key == value
                      ? c.fg.withValues(alpha: 0.07)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(minHeight > 0 ? 22 : 18),
                ),
                child: Align(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    e.value,
                    style: TextStyle(
                      fontSize: AppType.t13_5,
                      fontWeight: e.key == value
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: e.key == value ? c.fg : c.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The solid ink key for a sheet's one primary action.
class InkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const InkButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        minimumSize: const Size(88, 44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}
