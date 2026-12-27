import 'package:drift/drift.dart';
import '../../features/habits/data/habit_tables.dart';
import '../../features/tasks/data/tasks.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Habits, HabitLogs, Tasks])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.addColumn(habits, habits.timeMinutes);
      if (from < 3) {
        await m.addColumn(habits, habits.description);
        await m.addColumn(habits, habits.weekdays);
        await m.addColumn(habits, habits.target);
        await m.addColumn(habits, habits.unit);
        await m.addColumn(habits, habits.reminder);
        await m.addColumn(habitLogs, habitLogs.amount);
      }
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
