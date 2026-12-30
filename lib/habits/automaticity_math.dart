/// One answer to the automaticity question for a habit: "I do it without
/// having to remember", from 1 (not at all) to 7 (completely). This is the
/// single item from the Self-Report Behavioural Automaticity Index (Gardner
/// et al. 2012), which tracks habit strength better than counting check-ins.
class AutomaticityCheck {
  final int epochDay;
  final int score;

  const AutomaticityCheck(this.epochDay, this.score);

  Map<String, dynamic> toJson() => {'day': epochDay, 'score': score};

  factory AutomaticityCheck.fromJson(Map<String, dynamic> json) =>
      AutomaticityCheck(json['day'] as int, json['score'] as int);
}

/// Measures how automatic a habit has become, so the app can step back once
/// it is. Ported from Trackd.
///
/// - Habits take weeks to months to form: a median of 66 days, ranging from
///   18 to 254 (Lally et al. 2010), and 68 to 78 days for gym visits
///   (Buyalskaya et al. 2023). The 90-day arc covers the typical range
///   without promising a magic number.
/// - Reminders help people act but can stand in for the cue that should take
///   over (Stawarz et al. 2015). So once two answers in a row say the habit
///   runs on its own, reminders stop, and they come back if it slips.
abstract final class AutomaticityMath {
  static const minScore = 1;
  static const maxScore = 7;

  /// Days of practice before the first question.
  static const firstCheckAfterDays = 14;

  /// How often the question comes back while the habit is still forming.
  static const checkEveryDays = 14;

  /// Once a habit runs on its own, a lighter check catches drift.
  static const checkEveryDaysAutomatic = 28;

  /// An answer this high or higher counts as "runs on its own".
  static const automaticScore = 6;

  /// That many such answers in a row are needed.
  static const automaticInARow = 2;

  /// Scheduled days missed in a row that bring faded reminders back.
  static const driftLapseDays = 2;

  static const arcDays = 90;

  /// Lally et al. 2010's median, marked on the arc.
  static const medianDays = 66;

  /// The latest [automaticInARow] answers are all [automaticScore] or more.
  static bool isAutomatic(List<AutomaticityCheck> checks) {
    final sorted = [...checks]
      ..sort((a, b) => a.epochDay.compareTo(b.epochDay));
    if (sorted.length < automaticInARow) return false;
    return sorted
        .sublist(sorted.length - automaticInARow)
        .every((c) => c.score >= automaticScore);
  }

  /// Whether to ask today. [firstDone] is the habit's first check-in.
  static bool isCheckDue(
    int? firstDone,
    List<AutomaticityCheck> checks,
    int today,
  ) {
    if (firstDone == null || today - firstDone < firstCheckAfterDays) {
      return false;
    }
    if (checks.isEmpty) return true;
    final last = checks.map((c) => c.epochDay).reduce((a, b) => a > b ? a : b);
    final every = isAutomatic(checks)
        ? checkEveryDaysAutomatic
        : checkEveryDays;
    return today - last >= every;
  }

  /// Reminders stay off while the habit runs on its own and hasn't slipped.
  static bool remindersFaded(List<AutomaticityCheck> checks, int lapseDays) =>
      isAutomatic(checks) && lapseDays < driftLapseDays;

  /// Day of the 90-day arc, counted from the first check-in (day 1).
  static int arcDay(int? firstDone, int today) {
    if (firstDone == null || today < firstDone) return 0;
    final day = today - firstDone + 1;
    return day > arcDays ? arcDays : day;
  }
}
