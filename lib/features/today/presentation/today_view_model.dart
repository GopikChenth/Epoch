import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/database/app_database.dart';
import '../../../platform/storage.dart';
import '../../../platform/reminders.dart';
import '../data/local_planner.dart';
import '../domain/plan.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(
    LazyDatabase(
      () async => NativeDatabase.createInBackground(await databaseFile()),
    ),
  );
  ref.onDispose(db.close);
  Reminders.listen(() => db.markTablesUpdated({db.habitLogs}));
  ref.onDispose(() => Reminders.listen(null));
  return db;
});
final plannerProvider = Provider<Planner>(
  (ref) => LocalPlanner(ref.watch(databaseProvider)),
);

final planProvider = StreamProvider.autoDispose.family<List<Item>, DateTime>(
  (ref, day) => ref.watch(plannerProvider).watch(day),
);

final habitsForDayProvider = StreamProvider.autoDispose
    .family<List<Item>, DateTime>(
      (ref, day) => ref.watch(plannerProvider).watchHabitsForDay(day),
    );

final tasksForDayProvider = StreamProvider.autoDispose
    .family<List<Item>, DateTime>(
      (ref, day) => ref.watch(plannerProvider).watchTasks(day),
    );
