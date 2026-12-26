import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import 'brand_mark.dart';

class WorkspaceHeader extends StatelessWidget {
  final String sectionLabel;
  final String? tagLabel;
  final String? noteTitle;
  final VoidCallback? onHome;
  final VoidCallback? onSection;
  final VoidCallback? onOpenCommandPalette;
  final VoidCallback? onMenu;
  final bool isMobile;
  final bool headerSearch;

  /// Phones, a tab other than Home: the tab's name as the page title (t28)
  /// under the brand-and-Search bar, so every tab opens the same way.
  final String? pageTitle;
  final VoidCallback? onSearchTap;

  /// Told where the mark is on phones, for the introduction's dot to land
  /// on; its full stop is left out while that is on its way. No key, as two
  /// headers cross-fade when a note opens or closes.
  final ValueChanged<BuildContext>? onMark;
  final bool markStop;

  const WorkspaceHeader({
    super.key,
    required this.sectionLabel,
    this.tagLabel,
    this.noteTitle,
    this.onHome,
    this.onSection,
    this.onOpenCommandPalette,
    this.onMenu,
    this.isMobile = false,
    this.headerSearch = false,
    this.pageTitle,
    this.onSearchTap,
    this.onMark,
    this.markStop = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = noteTitle?.trim();
    final hasNote = title != null && title.isNotEmpty;

    if (isMobile && headerSearch && onSearchTap != null) {
      final bar = Container(
        height: 50,
        padding: const EdgeInsets.only(left: 8, right: 10),
        decoration: BoxDecoration(
          color: c.bg,
          border: pageTitle == null
              ? Border(bottom: BorderSide(color: c.border))
              : null,
        ),
        child: Row(
          children: [
            if (onMenu != null)
              IconButton(
                onPressed: onMenu,
                tooltip: 'Open navigation',
                icon: Icon(Icons.menu_rounded, size: 22, color: c.fg),
                visualDensity: VisualDensity.compact,
              )
            else
              // Navigation lives at the bottom (swipe up on the dock); the
              // corner just carries the mark.
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: ExcludeSemantics(
                  child: Builder(
                    builder: (context) {
                      onMark?.call(context);
                      return BrandMark(
                        size: 20,
                        fg: c.fg,
                        accent: markStop ? null : Colors.transparent,
                      );
                    },
                  ),
                ),
              ),
            const Spacer(),
            InkWell(
              onTap: onSearchTap,
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border.all(color: c.border),
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.search, size: 16, color: c.muted),
                    const SizedBox(width: 6),
                    Text(
                      'Search',
                      style: TextStyle(fontSize: AppType.t12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
      if (pageTitle == null) return bar;
      return Container(
        decoration: BoxDecoration(
          color: c.bg,
          border: Border(bottom: BorderSide(color: c.border)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bar,
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
              child: Semantics(
                header: true,
                child: Text(
                  pageTitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppType.t28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    height: 1.15,
                    color: c.fg,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      height: isMobile ? 50 : 54,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? (onMenu != null ? 8 : 20) : 18,
      ),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          if (isMobile && onMenu != null)
            IconButton(
              onPressed: onMenu,
              tooltip: 'Open navigation',
              icon: Icon(Icons.menu_rounded, size: 22, color: c.fg),
              visualDensity: VisualDensity.compact,
            ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (isMobile && !hasNote)
                    Text(
                      sectionLabel,
                      style: TextStyle(
                        color: c.fg,
                        fontSize: AppType.t15,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else ...[
                    _Crumb(
                      label: isMobile ? sectionLabel : 'Workspace',
                      onTap: onHome,
                      muted: !isMobile,
                    ),
                    if (!isMobile || hasNote) ...[
                      _separator(c),
                      _Crumb(
                        label: tagLabel ?? sectionLabel,
                        onTap: onSection,
                        muted: hasNote,
                      ),
                    ],
                    if (hasNote) ...[
                      _separator(c),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.fg,
                          fontSize: isMobile ? AppType.t15 : AppType.t13_5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          if (onOpenCommandPalette != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _CommandButton(
                isMobile: isMobile,
                onPressed: onOpenCommandPalette!,
              ),
            ),
        ],
      ),
    );
  }

  Widget _separator(AppColors c) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Icon(Icons.chevron_right, size: 14, color: c.muted),
  );
}

class _Crumb extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool muted;

  const _Crumb({required this.label, this.onTap, this.muted = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Text(
      label,
      style: TextStyle(
        color: muted ? c.muted : c.fg,
        fontSize: AppType.t13_5,
        fontWeight: muted ? FontWeight.w400 : FontWeight.w600,
      ),
    );
    if (onTap == null) return text;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: text,
      ),
    );
  }
}

class _CommandButton extends StatelessWidget {
  final bool isMobile;
  final VoidCallback onPressed;

  const _CommandButton({required this.isMobile, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 8 : 10,
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search, size: 16, color: c.muted),
            if (!isMobile) ...[
              const SizedBox(width: 6),
              Text(
                'Search or jump',
                style: TextStyle(fontSize: AppType.t12, color: c.muted),
              ),
              const SizedBox(width: 8),
              Text(
                'Ctrl K',
                style: TextStyle(
                  fontSize: AppType.t10,
                  color: c.muted,
                  fontFamily: c.monoFontFamily,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
