/// How much the learner has practised: messages they sent, per day in their own time zone.
class Practice {
  Practice({required this.goal, required Map<DateTime, int> days})
      : _days = {
          for (final e in days.entries)
            if (e.value > 0) _date(e.key): e.value,
        };

  /// Messages a day the learner is aiming for.
  final int goal;
  final Map<DateTime, int> _days;

  /// UTC midnight of a calendar date, so stepping by a day never trips over clock changes.
  static DateTime _date(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  int get totalMessages => _days.values.fold(0, (a, b) => a + b);
  int get daysPractised => _days.length;

  int messagesOn(DateTime day) => _days[_date(day)] ?? 0;
  bool goalMetOn(DateTime day) => messagesOn(day) >= goal;

  /// Days in a row with practice, up to [now]. A day still counts if the goal wasn't reached, and
  /// today only breaks the streak once it's over.
  int streak(DateTime now) {
    var day = _date(now);
    if (messagesOn(day) == 0) day = day.subtract(const Duration(days: 1));
    var n = 0;
    while (messagesOn(day) > 0) {
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// The seven days ending with [now], oldest first.
  static List<DateTime> lastWeek(DateTime now) => [
        for (var i = 6; i >= 0; i--) _date(now).subtract(Duration(days: i)),
      ];

  factory Practice.fromRows({required int goal, required List<Map<String, dynamic>> rows}) => Practice(
        goal: goal,
        days: {for (final r in rows) DateTime.parse(r['day'] as String): r['messages'] as int},
      );
}
