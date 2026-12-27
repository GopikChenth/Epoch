import '../../../shared/time/day.dart';

class CommitStreak {
  CommitStreak(this.days, this.today);
  final Set<DateTime> days;
  final DateTime today;
  static const step = Duration(days: 1);

  static DateTime localDay(String timestamp) =>
      calendarDay(DateTime.parse(timestamp).toLocal());

  int get current {
    var cursor = days.contains(today) ? today : today.subtract(step);
    var count = 0;
    while (days.contains(cursor)) {
      count++;
      cursor = cursor.subtract(step);
    }
    return count;
  }

  int get best {
    var longest = 0;
    for (final day in days) {
      if (days.contains(day.subtract(step))) continue;
      var cursor = day;
      var length = 0;
      while (!cursor.isAfter(today) && days.contains(cursor)) {
        length++;
        cursor = cursor.add(step);
      }
      if (length > longest) longest = length;
    }
    return longest;
  }
}
