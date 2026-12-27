import 'package:drift/drift.dart';
import '../../../data/database/app_database.dart';
import '../domain/plan.dart';
import '../../habits/domain/habit_history.dart';
import '../../../platform/reminders.dart';

class LocalPlanner implements Planner {
  LocalPlanner(this.db);
  final AppDatabase db;

  @override
  Stream<List<Item>> watch(DateTime day) => _items(day, 1 << (day.weekday - 1));

  @override
  Stream<List<HabitHistory>> watchHabits(DateTime today) =>
      _items(today, 127).map(
        (items) => [
          for (final item in items)
            if (item.history != null) item.history!,
        ],
      );

  Stream<List<Item>> _items(DateTime day, int weekdayMask) => db
      .customSelect(
        '''SELECT h.id, h.title, 0 AS done, 0 AS kind, h.first_day, h.time_minutes, l.day AS logged,
 h.description, h.weekdays, h.target, h.unit, h.reminder, l.amount, h.weekly_goal, l.recovery
 FROM habits h LEFT JOIN habit_logs l ON h.id=l.habit
 WHERE h.first_day <= ?1 AND (h.weekly_goal IS NOT NULL OR (h.weekdays & ?2) != 0)
 UNION ALL SELECT id, title, done, 1, NULL, reminder_minutes, NULL, NULL, NULL, NULL, NULL, NULL, NULL,NULL,NULL FROM tasks WHERE day = ?1
 ORDER BY kind, id''',
        variables: [Variable.withDateTime(day), Variable.withInt(weekdayMask)],
        readsFrom: {db.habits, db.habitLogs, db.tasks},
      )
      .watch()
      .map((rows) {
        final groups = <(Kind, int), List<QueryRow>>{};
        for (final row in rows) {
          final key = (Kind.values[row.read<int>('kind')], row.read<int>('id'));
          (groups[key] ??= []).add(row);
        }
        return groups.entries.map((entry) {
          final (kind, id) = entry.key;
          final row = entry.value.first;
          final target = row.readNullable<double>('target');
          final amounts = <DateTime, double>{};
          final completed = <DateTime>{};
          final excused = <DateTime, Recovery>{};
          for (final log in entry.value) {
            final date = log.readNullable<DateTime>('logged')?.toUtc();
            if (date == null) continue;
            final amount = log.readNullable<double>('amount');
            if (amount != null) amounts[date] = amount;
            if (log.readNullable<String>('recovery') case final reason?) {
              excused[date] = Recovery.values.byName(reason);
              continue;
            }
            if (target == null || amount == null || amount >= target) {
              completed.add(date);
            }
          }
          final history = kind == Kind.task
              ? null
              : HabitHistory(
                  row.read<DateTime>('first_day').toUtc(),
                  row.readNullable<int>('time_minutes'),
                  completed,
                  amounts: amounts,
                  recovery: excused,
                  options: HabitOptions(
                    weeklyGoal: row.readNullable<int>('weekly_goal'),
                    description: row.read<String>('description'),
                    weekdays: row.read<int>('weekdays'),
                    target: target,
                    unit: row.read<String>('unit'),
                    reminder: row.read<bool>('reminder'),
                  ),
                );
          return (
            id: id,
            title: row.read<String>('title'),
            kind: kind,
            done: history?.completed.contains(day) ?? row.read<bool>('done'),
            history: history,
            reminderMinutes: kind == Kind.task
                ? row.readNullable<int>('time_minutes')
                : null,
          );
        }).toList();
      });

  @override
  Future<void> save(
    Kind kind,
    DateTime day,
    String title, {
    int? id,
    int? timeMinutes,
    HabitOptions options = const HabitOptions(),
    Map<DateTime, Recovery?> recovery = const {},
  }) async {
    final name = title.trim();
    if (name.isEmpty) throw ArgumentError('Title required');
    if (kind == Kind.habit) {
      final target = options.target;
      if ((options.weeklyGoal ?? 1) < 1 ||
          (options.weeklyGoal ?? 1) > 7 ||
          options.weekdays < 1 ||
          options.weekdays > 127 ||
          (target != null && (!target.isFinite || target <= 0)) ||
          (options.reminder && timeMinutes == null)) {
        throw ArgumentError('Invalid habit options');
      }
      final values = HabitsCompanion(
        weeklyGoal: Value(options.weeklyGoal),
        title: Value(name),
        timeMinutes: Value(timeMinutes),
        description: Value(options.description),
        weekdays: Value(options.weekdays),
        target: Value(target),
        unit: Value(options.unit),
        reminder: Value(options.reminder),
      );
      final int habitId;
      if (id == null) {
        habitId = await db
            .into(db.habits)
            .insert(values.copyWith(firstDay: Value(day)));
      } else {
        habitId = id;
        await db.transaction(() async {
          await (db.update(
            db.habits,
          )..where((h) => h.id.equals(id))).write(values);
          for (final entry in recovery.entries) {
            final date = entry.key;
            final current =
                await (db.select(db.habitLogs)
                      ..where((l) => l.habit.equals(id) & l.day.equals(date)))
                    .getSingleOrNull();
            if (entry.value == null) {
              if (current?.recovery == null) continue;
              if (current!.amount == null) {
                await db.delete(db.habitLogs).delete(current);
                continue;
              }
            } else if (current != null &&
                current.recovery == null &&
                (target == null ||
                    current.amount == null ||
                    current.amount! >= target)) {
              throw StateError('Clear the completed day first');
            }
            await db
                .into(db.habitLogs)
                .insertOnConflictUpdate(
                  HabitLogsCompanion.insert(
                    habit: id,
                    day: date,
                    recovery: Value(entry.value?.name),
                  ),
                );
          }
        });
      }
      if (options.reminder || id != null) {
        final habit = await (db.select(
          db.habits,
        )..where((h) => h.id.equals(habitId))).getSingle();
        await Reminders.update(habitId, habit);
      }
    } else {
      final minutes = options.reminder ? timeMinutes : null;
      final values = TasksCompanion.insert(
        title: name,
        day: day,
        reminderMinutes: Value(minutes),
      );
      final taskId = id ?? await db.into(db.tasks).insert(values);
      if (id != null) {
        await (db.update(
          db.tasks,
        )..where((t) => t.id.equals(id))).write(values);
      }
      if (minutes != null || id != null) await syncTask(taskId);
    }
  }

  Future<void> syncTask(int id) async {
    final task = await (db.select(
      db.tasks,
    )..where((t) => t.id.equals(id))).getSingle();
    await Reminders.task(id, task.done ? null : task);
  }

  @override
  Future<void> check(Item item, DateTime day, {double? amount}) async {
    if (amount != null && (!amount.isFinite || amount < 0)) {
      throw ArgumentError('Invalid amount');
    }
    if (item.kind == Kind.task) {
      await (db.update(db.tasks)..where((t) => t.id.equals(item.id))).write(
        TasksCompanion(done: Value(!item.done)),
      );
      if (item.reminderMinutes != null) await syncTask(item.id);
    } else if (amount == 0 ||
        (amount == null && item.history!.completed.contains(day))) {
      await (db.delete(
        db.habitLogs,
      )..where((l) => l.habit.equals(item.id) & l.day.equals(day))).go();
    } else {
      await db.transaction(() async {
        await (db.update(db.habits)..where(
              (h) => h.id.equals(item.id) & h.firstDay.isBiggerThanValue(day),
            ))
            .write(HabitsCompanion(firstDay: Value(day)));
        await db
            .into(db.habitLogs)
            .insertOnConflictUpdate(
              HabitLogsCompanion.insert(
                habit: item.id,
                day: day,
                amount: Value(amount),
                recovery: const Value(null),
              ),
            );
      });
    }
  }

  @override
  Future<void> remove(Item item) async {
    if (item.kind == Kind.task) {
      await (db.delete(db.tasks)..where((t) => t.id.equals(item.id))).go();
      await Reminders.task(item.id, null);
    } else {
      await (db.delete(db.habits)..where((h) => h.id.equals(item.id))).go();
      if (item.history!.options.reminder) await Reminders.update(item.id, null);
    }
  }
}
