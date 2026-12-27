class HabitOptions {
  const HabitOptions({
    this.description = '',
    this.weekdays = 127,
    this.target,
    this.unit = '',
    this.reminder = false,
  });
  final String description, unit;
  final int weekdays;
  final double? target;
  final bool reminder;

  bool scheduled(DateTime date) => weekdays & (1 << (date.weekday - 1)) != 0;
  String format(double amount) =>
      '${amount.toString().replaceFirst(RegExp(r'\.0$'), '')} $unit'.trim();
}

class HabitHistory {
  HabitHistory(
    this.firstDay,
    this.timeMinutes,
    this.completed, {
    this.options = const HabitOptions(),
    this.amounts = const {},
  });
  final HabitOptions options;
  final Map<DateTime, double> amounts;
  final DateTime firstDay;
  final int? timeMinutes;
  final Set<DateTime> completed;

  // Leave today's streak intact until the day ends.
  int streak(DateTime day, DateTime today) {
    var cursor = day.isAfter(today) ? today : day;
    const step = Duration(days: 1);
    if (cursor == today && !completed.contains(cursor)) {
      cursor = cursor.subtract(step);
    }
    var count = 0;
    while (!cursor.isBefore(firstDay)) {
      if (options.scheduled(cursor)) {
        if (!completed.contains(cursor)) break;
        count++;
      }
      cursor = cursor.subtract(step);
    }
    return count;
  }
}
