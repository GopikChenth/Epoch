enum Recovery { rest, skip, freeze }

class HabitOptions {
  const HabitOptions({
    this.description = '',
    this.weekdays = 127,
    this.target,
    this.unit = '',
    this.reminder = false,
    this.weeklyGoal,
  });
  final String description, unit;
  final int weekdays;
  final int? weeklyGoal;
  final double? target;
  final bool reminder;

  static final _trailingZero = RegExp(r'\.0$');

  bool scheduled(DateTime date) =>
      weeklyGoal != null || weekdays & (1 << (date.weekday - 1)) != 0;
  String format(double amount) =>
      '${amount.toString().replaceFirst(_trailingZero, '')} $unit'.trim();
}

class HabitHistory {
  HabitHistory(
    this.firstDay,
    this.timeMinutes,
    this.completed, {
    this.options = const HabitOptions(),
    this.amounts = const {},
    this.recovery = const {},
  });
  final HabitOptions options;
  final Map<DateTime, double> amounts;
  final Map<DateTime, Recovery> recovery;
  final DateTime firstDay;
  final int? timeMinutes;
  final Set<DateTime> completed;

  // Leave today's streak intact until the day ends.
  int streak(DateTime day, DateTime today) => _runs(day, today).first;
  int bestStreak(DateTime today) =>
      _runs(today, today).reduce((a, b) => a > b ? a : b);

  Iterable<int> _runs(DateTime day, DateTime today) sync* {
    var cursor = day.isAfter(today) ? today : day;
    const step = Duration(days: 1);
    if (options.weeklyGoal case final goal?) {
      var monday = cursor.subtract(Duration(days: cursor.weekday - 1));
      var weeks = 0;
      while (true) {
        final sunday = monday.add(const Duration(days: 6));
        if (sunday.isBefore(firstDay)) break;
        var done = 0, excused = 0;
        for (var i = 0; i < 7; i++) {
          final date = monday.add(Duration(days: i));
          if (date.isAfter(cursor)) break;
          if (completed.contains(date)) done++;
          if (recovery.containsKey(date)) excused++;
        }
        if (done >= goal) {
          weeks++;
        } else if (done + excused < goal && sunday.isBefore(today)) {
          yield weeks;
          weeks = 0;
        }
        monday = monday.subtract(const Duration(days: 7));
      }
      yield weeks;
      return;
    }
    if (cursor == today && !completed.contains(cursor)) {
      cursor = cursor.subtract(step);
    }
    var count = 0;
    while (!cursor.isBefore(firstDay)) {
      if (options.scheduled(cursor) && !recovery.containsKey(cursor)) {
        if (!completed.contains(cursor)) {
          yield count;
          count = 0;
        } else {
          count++;
        }
      }
      cursor = cursor.subtract(step);
    }
    yield count;
  }
}
