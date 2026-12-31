import 'dart:async';
import 'package:drift/drift.dart';
import '../../../data/database/app_database.dart';
import '../domain/plan.dart';
import '../../habits/domain/habit_history.dart';
import '../../../platform/reminders.dart';

typedef _HabitRecord = ({int id, String title, HabitHistory history});

class LocalPlanner implements Planner {
  LocalPlanner(this.db);
  final AppDatabase db;

  final _habitBroadcast = StreamController<List<_HabitRecord>>.broadcast();
  StreamSubscription<Set<TableUpdate>>? _habitUpdatesSub;
  List<_HabitRecord> _cachedHabits = const [];
  var _hasCachedHabits = false;
  var _activeHabitListeners = 0;
  var _refreshingHabits = false;
  var _habitsDirty = false;

  Future<void> _refreshHabits() async {
    if (_refreshingHabits) {
      _habitsDirty = true;
      return;
    }
    _refreshingHabits = true;
    try {
      do {
        _habitsDirty = false;
        final records = await db.transaction(() async {
          final habitRows = await (db.select(
            db.habits,
          )..orderBy([(h) => OrderingTerm.asc(h.id)])).get();
          if (habitRows.isEmpty) return const <_HabitRecord>[];
          final logRows = await db.select(db.habitLogs).get();
          final targetById = {for (final h in habitRows) h.id: h.target};
          final amountsById = <int, Map<DateTime, double>>{};
          final completedById = <int, Set<DateTime>>{};
          final recoveryById = <int, Map<DateTime, Recovery>>{};
          for (final log in logRows) {
            if (!targetById.containsKey(log.habit)) continue;
            final target = targetById[log.habit];
            final date = log.day.toUtc();
            final amount = log.amount;
            if (amount != null) {
              (amountsById[log.habit] ??= {})[date] = amount;
            }
            if (log.recovery case final reason?) {
              (recoveryById[log.habit] ??= {})[date] = Recovery.values.byName(
                reason,
              );
              continue;
            }
            if (target == null || amount == null || amount >= target) {
              (completedById[log.habit] ??= {}).add(date);
            }
          }
          return [
            for (final h in habitRows)
              (
                id: h.id,
                title: h.title,
                history: HabitHistory(
                  h.firstDay.toUtc(),
                  h.timeMinutes,
                  completedById[h.id] ?? <DateTime>{},
                  amounts: amountsById[h.id] ?? const {},
                  recovery: recoveryById[h.id] ?? const {},
                  options: HabitOptions(
                    weeklyGoal: h.weeklyGoal,
                    description: h.description,
                    weekdays: h.weekdays,
                    target: h.target,
                    unit: h.unit,
                    reminder: h.reminder,
                  ),
                ),
              ),
          ];
        });
        if (_activeHabitListeners == 0) return;
        _cachedHabits = records;
        _hasCachedHabits = true;
        _habitBroadcast.add(records);
      } while (_habitsDirty && _activeHabitListeners > 0);
    } catch (e, s) {
      if (_activeHabitListeners > 0) _habitBroadcast.addError(e, s);
    } finally {
      _refreshingHabits = false;
    }
  }

  Stream<List<_HabitRecord>> _watchHabitRecords() => Stream.multi((controller) {
    _activeHabitListeners++;
    final sub = _habitBroadcast.stream.listen(
      controller.add,
      onError: controller.addError,
    );
    if (_hasCachedHabits) {
      controller.add(_cachedHabits);
    }
    if (_habitUpdatesSub == null) {
      _habitUpdatesSub = db
          .tableUpdates(TableUpdateQuery.onAllTables({db.habits, db.habitLogs}))
          .listen((_) => _refreshHabits());
      _refreshHabits();
    }
    controller.onCancel = () {
      sub.cancel();
      _activeHabitListeners--;
      if (_activeHabitListeners == 0) {
        final updates = _habitUpdatesSub;
        _habitUpdatesSub = null;
        _hasCachedHabits = false;
        _cachedHabits = const [];
        updates?.cancel();
      }
    };
  });

  @override
  Stream<List<HabitHistory>> watchHabits(DateTime today) {
    final normalized = today.toUtc();
    return _watchHabitRecords().map(
      (records) => [
        for (final r in records)
          if (!r.history.firstDay.isAfter(normalized)) r.history,
      ],
    );
  }

  @override
  Stream<List<Item>> watchHabitsForDay(DateTime day) {
    final normalized = day.toUtc();
    return _watchHabitRecords().map(
      (records) => [
        for (final r in records)
          if (!r.history.firstDay.isAfter(normalized) &&
              r.history.options.scheduled(normalized))
            (
              id: r.id,
              title: r.title,
              kind: Kind.habit,
              done: r.history.completed.contains(normalized),
              history: r.history,
              reminderMinutes: null,
            ),
      ],
    );
  }

  @override
  Stream<List<Item>> watchTasks(DateTime day) =>
      (db.select(db.tasks)
            ..where((t) => t.day.equals(day))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .watch()
          .map(
            (rows) => [
              for (final t in rows)
                (
                  id: t.id,
                  title: t.title,
                  kind: Kind.task,
                  done: t.done,
                  history: null,
                  reminderMinutes: t.reminderMinutes,
                ),
            ],
          );

  @override
  Stream<List<Item>> watch(DateTime day) => Stream.multi((controller) {
    List<Item>? habits;
    List<Item>? tasks;

    void emit() {
      if (habits != null && tasks != null && !controller.isClosed) {
        controller.add([...habits!, ...tasks!]);
      }
    }

    final habitsSub = watchHabitsForDay(day).listen((value) {
      habits = value;
      emit();
    }, onError: controller.addError);
    final tasksSub = watchTasks(day).listen((value) {
      tasks = value;
      emit();
    }, onError: controller.addError);
    controller.onCancel = () {
      habitsSub.cancel();
      tasksSub.cancel();
    };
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
          if (recovery.isEmpty) return;
          final normalizedKeys = [
            for (final date in recovery.keys) date.toUtc(),
          ];
          final existing =
              await (db.select(db.habitLogs)..where(
                    (l) => l.habit.equals(id) & l.day.isIn(normalizedKeys),
                  ))
                  .get();
          final byDay = {for (final row in existing) row.day.toUtc(): row};
          for (final entry in recovery.entries) {
            final date = entry.key.toUtc();
            final current = byDay[date];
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
      if (Reminders.supported && (options.reminder || id != null)) {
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
      if (Reminders.supported && (minutes != null || id != null)) {
        await syncTask(taskId);
      }
    }
  }

  Future<void> syncTask(int id) async {
    if (!Reminders.supported) return;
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
      if (Reminders.supported && item.reminderMinutes != null) {
        await syncTask(item.id);
      }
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
  Future<Future<void> Function()> remove(Item item) async {
    if (item.kind == Kind.task) {
      final task = await db.transaction(() async {
        final task = await (db.select(
          db.tasks,
        )..where((t) => t.id.equals(item.id))).getSingle();
        await db.delete(db.tasks).delete(task);
        return task;
      });
      await Reminders.task(item.id, null);
      return () async {
        await db.into(db.tasks).insert(task);
        if (!task.done && task.reminderMinutes != null) {
          await Reminders.task(task.id, task);
        }
      };
    }
    final (habit, logs, links) = await db.transaction(() async {
      final habit = await (db.select(
        db.habits,
      )..where((h) => h.id.equals(item.id))).getSingle();
      final logs = await (db.select(
        db.habitLogs,
      )..where((l) => l.habit.equals(item.id))).get();
      final links = await (db.select(
        db.codingLinks,
      )..where((l) => l.habit.equals(item.id))).get();
      await db.delete(db.habits).delete(habit);
      return (habit, logs, links);
    });
    if (habit.reminder) await Reminders.update(habit.id, null);
    return () async {
      await db.transaction(() async {
        await db.into(db.habits).insert(habit);
        await db.batch((b) {
          b.insertAll(db.habitLogs, logs);
          b.insertAll(db.codingLinks, links, mode: InsertMode.insertOrIgnore);
        });
      });
      if (habit.reminder) await Reminders.update(habit.id, habit);
    };
  }
}
