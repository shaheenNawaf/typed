import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../theme/app_motion.dart';
import 'mobile_nav.dart';

/// One choice in the + menu.
class CreateMenuItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// The largest pill, in the accent: Speak.
  final bool primary;

  const CreateMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });
}

/// The + menu (docs/VISUAL-IDENTITY.md, "The + button"): labelled pills
/// spring out of the + corner, 25 ms apart, over a dimmed page. Tapping
/// outside or × puts them away.
Future<void> showCreateMenu(
  BuildContext context, {
  required List<CreateMenuItem> items,
}) {
  final reduce = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black.withValues(alpha: 0.38),
      transitionDuration: reduce
          ? Duration.zero
          : const Duration(milliseconds: 420),
      reverseTransitionDuration: reduce
          ? Duration.zero
          : const Duration(milliseconds: 160),
      pageBuilder: (context, anim, _) => _CreateMenu(items: items, anim: anim),
    ),
  );
}

class _CreateMenu extends StatelessWidget {
  final List<CreateMenuItem> items;
  final Animation<double> anim;

  const _CreateMenu({required this.items, required this.anim});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final key = MobileNav.createKeyRect();
    final right = key == null ? 16.0 : size.width - key.right;
    final bottom = key == null
        ? MobileNav.occupiedHeight + MediaQuery.paddingOf(context).bottom + 4
        : size.height - key.top + 4;
    final n = items.length;
    return Stack(
      children: [
        Positioned(
          right: right,
          bottom: bottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < n; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  // The pill nearest the + leaves first; each one 25 ms on.
                  child: _Spring(
                    parent: anim,
                    delay: (n - 1 - i) * 25,
                    child: _Pill(
                      item: items[i],
                      onTap: () {
                        Navigator.of(context).pop();
                        items[i].onTap();
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
        // The + itself, above the dim: it shrinks to 56 and turns into ×.
        if (key != null)
          Positioned.fromRect(
            rect: key,
            child: _CloseKey(anim: anim),
          ),
      ],
    );
  }
}

class _CloseKey extends StatelessWidget {
  final Animation<double> anim;

  const _CloseKey({required this.anim});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final spring = CurvedAnimation(
      parent: anim,
      curve: AppMotion.curve(AppMotion.fastSpatial),
      reverseCurve: AppMotion.effects,
    );
    return Semantics(
      button: true,
      label: 'Close',
      excludeSemantics: true,
      onTap: () => Navigator.of(context).pop(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.of(context).pop();
        },
        child: AnimatedBuilder(
          animation: spring,
          builder: (context, _) {
            final v = spring.value;
            return Transform.scale(
              // 64 -> 56.
              scale: 1 - 0.125 * v,
              child: Container(
                decoration: BoxDecoration(
                  color: c.accent,
                  shape: BoxShape.circle,
                ),
                child: Transform.rotate(
                  // + turned an eighth is ×.
                  angle: 0.785398 * v,
                  child: Icon(Icons.add_rounded, size: 30, color: c.onAccent),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Scales from 0.9 and rises from the corner on the fast spatial spring,
/// [delay] ms after the menu opens; fades out on close.
class _Spring extends StatelessWidget {
  final Animation<double> parent;
  final int delay;
  final Widget child;

  const _Spring({
    required this.parent,
    required this.delay,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    const total = 420.0;
    final start = (delay / total).clamp(0.0, 0.5);
    final spring = CurvedAnimation(
      parent: parent,
      curve: Interval(start, 1, curve: AppMotion.curve(AppMotion.fastSpatial)),
      reverseCurve: AppMotion.effects,
    );
    return AnimatedBuilder(
      animation: spring,
      child: child,
      builder: (context, child) {
        final v = spring.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(12 * (1 - v), 24 * (1 - v)),
            child: Transform.scale(
              scale: 0.9 + 0.1 * v,
              alignment: Alignment.bottomRight,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _Pill extends StatelessWidget {
  final CreateMenuItem item;
  final VoidCallback onTap;

  const _Pill({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final primary = item.primary;
    final fg = primary ? c.onAccent : c.fg;
    return Material(
      color: primary ? c.accent : c.surface,
      shape: const StadiumBorder(),
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.3),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: primary ? 22 : 18,
            vertical: primary ? 16 : 12,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(item.icon, size: primary ? 22 : 20, color: fg),
              const SizedBox(width: 10),
              Text(
                item.label,
                style: TextStyle(
                  fontSize: primary ? AppType.t15 : AppType.t15,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
