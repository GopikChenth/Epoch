import 'dart:convert';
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
  await db
      .into(db.gymPlans)
      .insertOnConflictUpdate(
        GymPlan(
          day: date,
          routineId: routine.id,
          name: routine.name,
          exercises: routine.exercises,
        ),
      );
}

class GymProgress {
  GymProgress(this.plan)
    : exercises = (jsonDecode(plan.exercises) as List).cast<String>();
  final GymPlan plan;
  final List<String> exercises;
  final _logged = <String>{};
  bool logged(String exercise) =>
      _logged.contains(exercise.trim().toLowerCase());
  int get count => exercises.where(logged).length;
  bool get complete => exercises.isNotEmpty && exercises.every(logged);
  String get summary =>
      complete ? 'Routine complete' : '$count/${exercises.length} exercises';
}

class _GymSchedule extends HabitOptions {
  _GymSchedule(this.dates);
  final Set<DateTime> dates;
  @override
  bool scheduled(DateTime date) => dates.contains(date);
}

// Derive completion from logged sets so edits, removals and restores stay in sync.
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
