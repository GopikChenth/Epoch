import '../../habits/domain/habit_history.dart';

DateTime mondayOf(DateTime date) =>
    date.subtract(Duration(days: date.weekday - 1));

class HabitAnalytics {
  HabitAnalytics(
    List<HabitHistory> histories,
    DateTime start,
    DateTime end,
    DateTime today,
  ) {
    final stop = end.isBefore(today) ? end : today;
    for (final habit in histories) {
      if (habit.firstDay.isAfter(stop)) continue;
      for (
        var week = mondayOf(start);
        !week.isAfter(stop);
        week = week.add(const Duration(days: 7))
      ) {
        final weekly = habit.options.weeklyGoal;
        final open = <DateTime>[];
        var done = 0, excused = 0;
        for (var i = 0; i < 7; i++) {
          final d = week.add(Duration(days: i));
          if (d.isBefore(habit.firstDay) || !habit.options.scheduled(d)) {
            continue;
          }
          final inside = !d.isBefore(start) && !d.isAfter(stop);
          if (!d.isAfter(today) && habit.recovery.containsKey(d)) {
            excused++;
          } else if (!d.isAfter(today) && habit.completed.contains(d)) {
            done++;
            if (inside && (weekly == null || done <= weekly)) completed++;
          } else {
            open.add(d);
            if (inside && weekly == null) missed++;
          }
        }
        // Flexible goals remain open until the last available days of the week.
        if (weekly != null && weekly > done + excused) {
          missed += open.reversed
              .take(weekly - done - excused)
              .where((d) => !d.isBefore(start) && !d.isAfter(stop))
              .length;
        }
      }
      for (final date in habit.completed) {
        if (!date.isBefore(start) &&
            !date.isAfter(stop) &&
            !date.isBefore(habit.firstDay) &&
            habit.options.scheduled(date)) {
          activity.update(date, (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
  }

  static List<int> dailyCounts(
    List<HabitHistory> histories,
    DateTime weekStart,
    DateTime today,
  ) => List.generate(7, (i) {
    final date = weekStart.add(Duration(days: i));
    if (date.isAfter(today)) return 0;
    var count = 0;
    for (final habit in histories) {
      if (!date.isBefore(habit.firstDay) &&
          habit.options.scheduled(date) &&
          habit.completed.contains(date)) {
        count++;
      }
    }
    return count;
  });

  final activity = <DateTime, int>{};
  int completed = 0, missed = 0;
  int get total => completed + missed;
  double get score => total == 0 ? 0 : completed / total;
  int count(DateTime d) => activity[d] ?? 0;
}
