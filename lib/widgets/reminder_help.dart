import 'package:flutter/material.dart';

import '../habits/reminder_health.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';

/// The phone settings that hold reminders back, each opening where it is
/// changed and ticked once it is.
Future<void> showReminderHelp(BuildContext context) async {
  final health = await ReminderHealth.read();
  if (health == null || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.panel),
      ),
    ),
    builder: (_) => _ReminderHelp(health),
  );
}

class _ReminderHelp extends StatefulWidget {
  final ReminderHealth health;

  const _ReminderHelp(this.health);

  @override
  State<_ReminderHelp> createState() => _ReminderHelpState();
}

class _ReminderHelpState extends State<_ReminderHelp>
    with WidgetsBindingObserver {
  late var _needs = widget.health.needs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the phone's settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    ReminderHealth.read().then((health) {
      if (mounted && health != null) setState(() => _needs = health.needs);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brand = widget.health.brand;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Keep reminders working',
                style: TextStyle(
                  fontSize: AppType.t22,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: c.fg,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                _needs.isEmpty
                    ? 'All set. They can get through now.'
                    : 'Your ${brand.isEmpty ? '' : '$brand '}phone held one '
                          'back. This lets them through.',
                style: TextStyle(
                  fontSize: AppType.t15,
                  height: 1.4,
                  color: c.muted,
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final need in ReminderNeed.values)
              if (widget.health.needs.contains(need))
                _NeedRow(need: need, met: !_needs.contains(need)),
          ],
        ),
      ),
    );
  }
}

class _NeedRow extends StatelessWidget {
  final ReminderNeed need;
  final bool met;

  const _NeedRow({required this.need, required this.met});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        button: true,
        checked: met,
        child: InkWell(
          onTap: met ? null : () => ReminderHealth.open(need),
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        need.title,
                        style: TextStyle(
                          fontSize: AppType.t15,
                          fontWeight: FontWeight.w500,
                          color: met ? c.muted : c.fg,
                        ),
                      ),
                      if (!met) ...[
                        const SizedBox(height: 2),
                        Text(
                          need.how,
                          style: TextStyle(
                            fontSize: AppType.t13_5,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  met ? Icons.check_rounded : Icons.chevron_right_rounded,
                  size: 22,
                  color: met ? c.accent : c.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
