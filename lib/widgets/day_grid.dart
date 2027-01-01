import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../habits/habit_dates.dart';
import '../theme/app_colors.dart';
import '../theme/app_metrics.dart';
import '../utils/date_format.dart';

/// Weeks of days, a column each, under the names of their months. What began
/// less than 13 weeks ago shows those 13 from its start; anything older shows
/// the last 26.
class DayGrid extends StatelessWidget {
  /// Epoch days.
  final int began;
  final int today;

  /// A day's box, with the corner radius that suits the size of the grid.
  final Widget Function(BuildContext context, int day, double radius) cell;

  const DayGrid({
    super.key,
    required this.began,
    required this.today,
    required this.cell,
  });

  static const gap = 3.0;

  static bool isYoung(int began, int today) =>
      today < WeekStart.ofEpoch(began) + 13 * 7;

  /// The days on show, first and count.
  static (int start, int count) span(int began, int today) =>
      isYoung(began, today)
      ? (WeekStart.ofEpoch(began), 13 * 7)
      : (WeekStart.ofEpoch(today) - 25 * 7, 26 * 7);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final young = isYoung(began, today);
    final (start, count) = span(began, today);
    final weeks = count ~/ 7;

    // A month is named over the week its 1st falls in; the first column
    // takes its own month when there is room before the next.
    final months = <int, String>{};
    for (var w = 0; w < weeks; w++) {
      final last = dateOfEpochDay(start + w * 7 + 6);
      if (last.day <= 7) months[w] = monthShort(last.month);
    }
    final room = young ? 2 : 3;
    if (!months.keys.any((w) => w < room)) {
      months[0] = monthShort(dateOfEpochDay(start).month);
    }
    // Nor one that would run off the right edge.
    months.removeWhere((w, _) => w > weeks - (young ? 1 : 2));

    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - gap * (weeks - 1)) / weeks;
        final height = math.min(22.0, math.max(width, 14.0));
        final radius = width < 17 ? 3.0 : 5.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: SizedBox(
                height: 16,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final e in months.entries)
                      Positioned(
                        left: e.key * (width + gap),
                        child: Text(
                          e.value,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontSize: AppType.t12,
                            height: 1.2,
                            color: c.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            for (var row = 0; row < 7; row++)
              Row(
                children: [
                  for (var w = 0; w < weeks; w++)
                    SizedBox(
                      width: width + (w < weeks - 1 ? gap : 0),
                      height: height + gap,
                      child: cell(context, start + w * 7 + row, radius),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  /// The space between boxes, kept inside the cell so taps never miss.
  static EdgeInsets inset(int began, int today, int day) {
    final (start, count) = span(began, today);
    final lastColumn = day - start >= count - 7;
    return EdgeInsets.only(right: lastColumn ? 0 : gap, bottom: gap);
  }
}
