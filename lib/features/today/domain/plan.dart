import '../../habits/domain/habit_history.dart';

enum Kind { habit, task }

typedef Item = ({
  int id,
  String title,
  bool done,
  Kind kind,
  HabitHistory? history,
  int? reminderMinutes,
});

abstract interface class Planner {
  Stream<List<HabitHistory>> watchHabits(DateTime today);
  Stream<List<Item>> watchHabitsForDay(DateTime day);
  Stream<List<Item>> watchTasks(DateTime day);
  Stream<List<Item>> watch(DateTime day);
  Future<void> save(
    Kind kind,
    DateTime day,
    String title, {
    int? id,
    int? timeMinutes,
    HabitOptions options = const HabitOptions(),
    Map<DateTime, Recovery?> recovery = const {},
  });
  Future<void> check(Item item, DateTime day, {double? amount});
  Future<Future<void> Function()> remove(Item item);
}
