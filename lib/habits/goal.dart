import 'habit_dates.dart';

enum LifeArea { financial, health, growth }

enum TimeHorizon { quarterly, yearly, twoYear, threeYear }

enum GoalTracking { metric, milestone }

class Milestone {
  final String id;
  String title;
  bool isDone;
  int sortOrder;

  Milestone({
    required this.id,
    required this.title,
    this.isDone = false,
    this.sortOrder = 0,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    if (isDone) 'isDone': true,
    'sortOrder': sortOrder,
  };

  factory Milestone.fromJson(Map<String, dynamic> json) => Milestone(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    isDone: json['isDone'] as bool? ?? false,
    sortOrder: json['sortOrder'] as int? ?? 0,
  );
}

/// A goal with a pace: how long is left and whether you're ahead or behind
/// the even line from start to due date. A linked habit moves a metric goal
/// by one each day it becomes done.
class Goal {
  final String id;
  String title;
  LifeArea lifeArea;
  TimeHorizon horizon;
  GoalTracking tracking;
  double targetValue;
  double currentValue;
  bool isCompleted;
  int sortOrder;
  String? habitId;

  /// Epoch day the goal began; with [horizon] it sets the due date.
  int createdAt;
  final List<Milestone> milestones;

  Goal({
    required this.id,
    required this.title,
    this.lifeArea = LifeArea.growth,
    this.horizon = TimeHorizon.quarterly,
    this.tracking = GoalTracking.metric,
    this.targetValue = 100,
    this.currentValue = 0,
    this.isCompleted = false,
    this.sortOrder = 0,
    this.habitId,
    required this.createdAt,
    List<Milestone>? milestones,
  }) : milestones = milestones ?? [];

  double get progress => targetValue > 0
      ? (currentValue / targetValue).clamp(0.0, 1.0).toDouble()
      : 0.0;

  /// A quarter goal ends with its calendar quarter, a year goal on Dec 31,
  /// and multi-year goals that many years after the goal began.
  DateTime get dueDate {
    final start = dateOfEpochDay(createdAt);
    return switch (horizon) {
      TimeHorizon.quarterly => DateTime(
        start.year,
        ((start.month - 1) ~/ 3) * 3 + 4,
        0,
      ),
      TimeHorizon.yearly => DateTime(start.year, 12, 31),
      TimeHorizon.twoYear => _addYears(start, 2),
      TimeHorizon.threeYear => _addYears(start, 3),
    };
  }

  /// Like java.time's plusYears: Feb 29 lands on Feb 28, not Mar 1.
  static DateTime _addYears(DateTime d, int years) {
    final lastDay = DateTime(d.year + years, d.month + 1, 0).day;
    return DateTime(d.year + years, d.month, d.day > lastDay ? lastDay : d.day);
  }

  /// Where a metric goal stands against an even pace, in the goal's units:
  /// positive is ahead, negative behind. Null for milestone goals.
  double? paceDelta(DateTime today) {
    if (tracking != GoalTracking.metric) return null;
    var total = epochDayOf(dueDate) - createdAt;
    if (total < 1) total = 1;
    final elapsed = (epochDayOf(today) - createdAt).clamp(0, total);
    return currentValue - targetValue * elapsed / total;
  }

  /// A linked habit's day became done (+1) or stopped being done (-1).
  void moveBy(int delta) {
    if (tracking != GoalTracking.metric) return;
    currentValue = currentValue + delta < 0 ? 0 : currentValue + delta;
    isCompleted = targetValue > 0 && currentValue >= targetValue;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'lifeArea': lifeArea.name,
    'horizon': horizon.name,
    'tracking': tracking.name,
    'targetValue': targetValue,
    'currentValue': currentValue,
    if (isCompleted) 'isCompleted': true,
    'sortOrder': sortOrder,
    if (habitId != null) 'habitId': habitId,
    'createdAt': createdAt,
    if (milestones.isNotEmpty)
      'milestones': [for (final m in milestones) m.toJson()],
  };

  factory Goal.fromJson(Map<String, dynamic> json) => Goal(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    lifeArea: LifeArea.values.firstWhere(
      (v) => v.name == json['lifeArea'],
      orElse: () => LifeArea.growth,
    ),
    horizon: TimeHorizon.values.firstWhere(
      (v) => v.name == json['horizon'],
      orElse: () => TimeHorizon.quarterly,
    ),
    tracking: GoalTracking.values.firstWhere(
      (v) => v.name == json['tracking'],
      orElse: () => GoalTracking.metric,
    ),
    targetValue: (json['targetValue'] as num?)?.toDouble() ?? 100,
    currentValue: (json['currentValue'] as num?)?.toDouble() ?? 0,
    isCompleted: json['isCompleted'] as bool? ?? false,
    sortOrder: json['sortOrder'] as int? ?? 0,
    habitId: json['habitId'] as String?,
    createdAt: json['createdAt'] as int? ?? todayEpochDay(),
    milestones: [
      for (final m in json['milestones'] as List? ?? const [])
        Milestone.fromJson((m as Map).cast<String, dynamic>()),
    ],
  );
}
