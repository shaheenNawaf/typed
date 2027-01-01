import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';

/// "‹ Tasks": the way back, named after where it goes.
class PageBack extends StatelessWidget {
  final String to;

  const PageBack({super.key, required this.to});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    void back() => Navigator.of(context).pop();
    return Semantics(
      button: true,
      label: 'Back to $to',
      excludeSemantics: true,
      onTap: back,
      child: InkWell(
        onTap: back,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chevron_left_rounded, size: 24, color: c.muted),
              const SizedBox(width: 2),
              Text(
                to,
                style: TextStyle(fontSize: AppType.t15, color: c.muted),
              ),
              const SizedBox(width: 10),
            ],
          ),
        ),
      ),
    );
  }
}
