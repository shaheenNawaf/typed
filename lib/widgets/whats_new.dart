import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../utils/release_notes.dart';

/// What changed after an update: a quiet row on Home, and the sheet it opens,
/// in the calm sheet style of the payday sheets.

/// Home's "you were updated" row. Never opens anything by itself.
class HomeUpdateRow extends StatelessWidget {
  final String version;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  const HomeUpdateRow({
    super.key,
    required this.version,
    required this.onOpen,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) => HomeNotice(
    icon: Icons.new_releases_outlined,
    text: 'Updated to $version',
    action: 'See what’s new',
    onOpen: onOpen,
    onDismiss: onDismiss,
  );
}

/// A quiet row on Home: something happened, what can be done about it, and
/// a way to wave it off.
class HomeNotice extends StatelessWidget {
  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  const HomeNotice({
    super.key,
    required this.icon,
    required this.text,
    required this.action,
    required this.onOpen,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(AppRadius.panel),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: '$text. $action',
              // excludeSemantics drops the InkWell's own tap.
              onTap: onOpen,
              excludeSemantics: true,
              child: InkWell(
                onTap: onOpen,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    child: Row(
                      children: [
                        Icon(
                          icon,
                          size: 18,
                          color: c.muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Wrap(
                            spacing: AppSpacing.s8,
                            runSpacing: 2,
                            children: [
                              Text(
                                text,
                                style: TextStyle(
                                  fontSize: AppType.t13_5,
                                  fontWeight: FontWeight.w500,
                                  color: c.fg,
                                ),
                              ),
                              Text(
                                action,
                                style: TextStyle(
                                  fontSize: AppType.t13_5,
                                  fontWeight: FontWeight.w600,
                                  color: c.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Icon(Icons.close_rounded, size: 18, color: c.muted),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}

/// The notes for [releases], with [earlier] folded under them. The voice model
/// row shows only when [hasVoiceUpdate] answers true and [onVoiceModel] can
/// act on it.
Future<void> showWhatsNewSheet(
  BuildContext context, {
  required List<Release> releases,
  required List<Release> earlier,
  Future<bool> Function()? hasVoiceUpdate,
  VoidCallback? onVoiceModel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.panel),
      ),
    ),
    builder: (_) => _WhatsNewSheet(
      releases: releases,
      earlier: earlier,
      hasVoiceUpdate: hasVoiceUpdate,
      onVoiceModel: onVoiceModel,
    ),
  );
}

class _WhatsNewSheet extends StatefulWidget {
  final List<Release> releases;
  final List<Release> earlier;
  final Future<bool> Function()? hasVoiceUpdate;
  final VoidCallback? onVoiceModel;

  const _WhatsNewSheet({
    required this.releases,
    required this.earlier,
    required this.hasVoiceUpdate,
    required this.onVoiceModel,
  });

  @override
  State<_WhatsNewSheet> createState() => _WhatsNewSheetState();
}

class _WhatsNewSheetState extends State<_WhatsNewSheet> {
  /// Asked once, and only when there is somewhere to send the answer.
  late final Future<bool>? _voiceUpdate;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _voiceUpdate = widget.onVoiceModel == null
        ? null
        : widget.hasVoiceUpdate?.call();
  }

  void _openVoiceModel() {
    Navigator.of(context).pop();
    widget.onVoiceModel!();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.s16),
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'What’s new',
              style: TextStyle(
                fontSize: AppType.t22,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final r in widget.releases) _ReleaseNotes(r),
                    if (widget.onVoiceModel != null)
                      FutureBuilder<bool>(
                        future: _voiceUpdate,
                        builder: (context, snapshot) => snapshot.data == true
                            ? _SheetRow(
                                icon: Icons.graphic_eq_rounded,
                                label: 'A better voice model is ready',
                                trailing: Icons.chevron_right_rounded,
                                onTap: _openVoiceModel,
                              )
                            : const SizedBox.shrink(),
                      ),
                    if (widget.earlier.isNotEmpty) ...[
                      Semantics(
                        button: true,
                        expanded: _open,
                        child: _SheetRow(
                          label: 'Earlier updates',
                          trailing: _open
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          onTap: () => setState(() => _open = !_open),
                        ),
                      ),
                      if (_open)
                        for (final r in widget.earlier) _ReleaseNotes(r),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: c.onAccent,
                minimumSize: const Size(88, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
              ),
              child: const Text(
                'Done',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One release: its version label, then what it brought.
class _ReleaseNotes extends StatelessWidget {
  final Release release;

  const _ReleaseNotes(this.release);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.s20,
            bottom: AppSpacing.s4,
          ),
          child: Text(
            'Typed ${release.version}',
            style: AppType.label(c.fg),
          ),
        ),
        for (final item in release.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(item.icon, size: 20, color: c.muted),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: AppType.t15,
                          fontWeight: FontWeight.w600,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        item.body,
                        style: TextStyle(
                          fontSize: AppType.t13_5,
                          height: 1.4,
                          color: c.muted,
                        ),
                      ),
                      if (item.moved != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.s6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.east_rounded,
                                size: 14,
                                color: c.muted,
                              ),
                              const SizedBox(width: AppSpacing.s6),
                              Expanded(
                                child: Text(
                                  item.moved!,
                                  style: TextStyle(
                                    fontSize: AppType.t13_5,
                                    color: c.fg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A full-width tappable line under the notes.
class _SheetRow extends StatelessWidget {
  final IconData? icon;
  final String label;
  final IconData trailing;
  final VoidCallback onTap;

  const _SheetRow({
    this.icon,
    required this.label,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: c.muted),
              const SizedBox(width: AppSpacing.s12),
            ],
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: AppType.t15, color: c.fg),
              ),
            ),
            Icon(trailing, size: 20, color: c.muted),
          ],
        ),
      ),
    );
  }
}
