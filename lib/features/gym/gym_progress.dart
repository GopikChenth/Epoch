import 'dart:convert';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/app_database.dart';
import '../habits/domain/habit_history.dart';
import '../settings/preferences.dart';
import '../today/presentation/today_view_model.dart';

String gymDate(DateTime day) => day.toIso8601String().split('T').first;

Future<void> assignRoutine(
  AppDatabase db,
  DateTime day,
  GymRoutine? routine,
) async {
  final date = gymDate(day);
  if (routine == null) {
    await (db.delete(db.gymPlans)..where((p) => p.day.equals(date))).go();
    return;
  }
  final previous = await (db.select(
    db.gymPlans,
  )..where((p) => p.day.equals(date))).getSingleOrNull();
  final marks = previous != null && previous.routineId == routine.id
      ? _marks(previous)
      : <String, bool>{};
  final names = (jsonDecode(routine.exercises) as List)
      .cast<String>()
      .map(_key)
      .toSet();
  marks.removeWhere((key, _) => !names.contains(key));
  await db
      .into(db.gymPlans)
      .insertOnConflictUpdate(
        GymPlan(
          day: date,
          routineId: routine.id,
          name: routine.name,
          exercises: routine.exercises,
          exerciseMarks: marks.isEmpty ? null : jsonEncode(marks),
        ),
      );
}

String _key(String exercise) => exercise.trim().toLowerCase();
Map<String, bool> _marks(GymPlan plan) =>
    Map<String, bool>.from(jsonDecode(plan.exerciseMarks ?? '{}'));

Future<void> markExercise(
  AppDatabase db,
  GymPlan plan,
  String exercise,
  bool done,
) => db.transaction(() async {
  final current = await (db.select(
    db.gymPlans,
  )..where((p) => p.day.equals(plan.day))).getSingleOrNull();
  if (current == null ||
      current.routineId != plan.routineId ||
      current.exercises != plan.exercises) {
    throw StateError('Routine has changed');
  }
  final marks = _marks(current);
  marks[_key(exercise)] = done;
  await (db.update(db.gymPlans)..where((p) => p.day.equals(plan.day))).write(
    GymPlansCompanion(exerciseMarks: Value(jsonEncode(marks))),
  );
});

Future<void> recordGymSet(AppDatabase db, GymSetsCompanion row) =>
    db.transaction(() async {
      await db.into(db.gymSets).insert(row);
      final plan = await (db.select(
        db.gymPlans,
      )..where((p) => p.day.equals(row.day.value))).getSingleOrNull();
      if (plan == null || plan.exerciseMarks == null) return;
      final marks = _marks(plan);
      final key = _key(row.exercise.value);
      if (marks[key] == false) {
        marks.remove(key);
        await (db.update(db.gymPlans)..where((p) => p.day.equals(plan.day)))
            .write(GymPlansCompanion(exerciseMarks: Value(jsonEncode(marks))));
      }
    });

class GymProgress {
  GymProgress(this.plan)
    : exercises = (jsonDecode(plan.exercises) as List).cast<String>();
  final GymPlan plan;
  final List<String> exercises;
  final _logged = <String>{};
  late final _manual = _marks(plan);
  bool checked(String exercise) =>
      _manual[_key(exercise)] ?? _logged.contains(_key(exercise));
  int get count => exercises.where(checked).length;
  bool get complete => exercises.isNotEmpty && exercises.every(checked);
  String get summary =>
      complete ? 'Routine complete' : '$count/${exercises.length} exercises';
}

class _GymSchedule extends HabitOptions {
  _GymSchedule(this.dates);
  final Set<DateTime> dates;
  @override
  bool scheduled(DateTime date) => dates.contains(date);
}

// Manual checks override automatic credit from logged sets for that day.
final gymProgressProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .customSelect(
        'SELECT DISTINCT p.*, s.exercise FROM gym_plans p LEFT JOIN gym_sets s ON p.day = s.day',
        readsFrom: {db.gymPlans, db.gymSets},
      )
      .watch()
      .map((rows) {
        final days = <DateTime, GymProgress>{};
        for (final row in rows) {
          final day = DateTime.parse("${row.read<String>('day')}T00:00:00Z");
          final progress = days.putIfAbsent(
            day,
            () => GymProgress(db.gymPlans.map(row.data)),
          );
          final exercise = row.readNullable<String>('exercise');
          if (exercise != null) {
            progress._logged.add(exercise.trim().toLowerCase());
          }
        }
        return days;
      });
});

final gymHistoryProvider = Provider.autoDispose.family<HabitHistory?, DateTime>(
  (ref, today) {
    preferences.gymListenable.addListener(ref.invalidateSelf);
    ref.onDispose(
      () => preferences.gymListenable.removeListener(ref.invalidateSelf),
    );
    if (!preferences.advancedGym) return null;
    final days = ref.watch(gymProgressProvider).value;
    if (days == null || days.isEmpty) return null;
    return HabitHistory(
      days.keys.reduce((a, b) => a.isBefore(b) ? a : b),
      null,
      {
        for (final entry in days.entries)
          if (!entry.key.isAfter(today) && entry.value.complete) entry.key,
      },
      options: _GymSchedule(days.keys.toSet()),
    );
  },
);
