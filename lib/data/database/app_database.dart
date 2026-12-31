import 'package:drift/drift.dart';
import '../../features/habits/data/habit_tables.dart';
import '../../features/tasks/data/tasks.dart';
import '../../features/github/data/projects.dart';

part 'app_database.g.dart';

// Keep each day's prescription intact when a routine is edited or removed.
class GymPlans extends Table {
  TextColumn get exerciseMarks => text().nullable()();
  TextColumn get day => text()();
  IntColumn get routineId => integer()();
  TextColumn get name => text()();
  TextColumn get exercises => text()();

  @override
  Set<Column> get primaryKey => {day};
}

class GymRoutines extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get exercises => text()();
}

@TableIndex(name: 'gym_sets_day_idx', columns: {#day, #id})
class GymSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get day => text()();
  TextColumn get exercise => text()();
  RealColumn get kg => real()();
  IntColumn get reps => integer()();
}

@DriftDatabase(
  tables: [
    Habits,
    HabitLogs,
    Tasks,
    Projects,
    CodingLinks,
    GymSets,
    GymRoutines,
    GymPlans,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);
  @override
  int get schemaVersion => 16;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 7) {
        await m.addColumn(habits, habits.weeklyGoal);
        await m.addColumn(habitLogs, habitLogs.recovery);
      }
      if (from < 4) {
        await m.addColumn(tasks, tasks.reminderMinutes);
        await m.createTable(projects);
      } else if (from < 6) {
        await transaction(() async {
          await customStatement('ALTER TABLE projects RENAME TO old_projects');
          await m.createTable(projects);
          final columns =
              'repo, branch, status, open_items, pushed, refreshed'
              '${from >= 5 ? ", author, commit_days" : ""}';
          await customStatement(
            'INSERT INTO projects ($columns) SELECT $columns FROM old_projects',
          );
          await customStatement('DROP TABLE old_projects');
        });
      }
      if (from < 2) await m.addColumn(habits, habits.timeMinutes);
      if (from < 3) {
        await m.addColumn(habits, habits.description);
        await m.addColumn(habits, habits.weekdays);
        await m.addColumn(habits, habits.target);
        await m.addColumn(habits, habits.unit);
        await m.addColumn(habits, habits.reminder);
        await m.addColumn(habitLogs, habitLogs.amount);
      }
      if (from < 8) {
        await m.createIndex(tasksDayIdx);
        await m.createIndex(habitsFirstDayIdx);
      }
      if (from < 9) await m.createTable(codingLinks);
      if (from < 11) await m.createTable(gymSets);
      if (from < 12) await m.createTable(gymRoutines);
      if (from < 13) await m.createIndex(gymSetsDayIdx);
      if (from < 14) await m.createTable(gymPlans);
      if (from >= 14 && from < 16) {
        await m.addColumn(gymPlans, gymPlans.exerciseMarks);
      }
      if (from >= 6 && from < 15) {
        await m.addColumn(projects, projects.archived);
      }
    },
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA busy_timeout = 5000');
      await customStatement('PRAGMA journal_mode = WAL');
    },
  );
}
