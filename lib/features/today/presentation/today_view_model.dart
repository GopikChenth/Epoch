import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/database/app_database.dart';
import '../../../platform/storage.dart';
import '../data/local_planner.dart';
import '../domain/plan.dart';

final plannerProvider = Provider<Planner>((ref) {
  final db = AppDatabase(
    LazyDatabase(
      () async => NativeDatabase.createInBackground(await databaseFile()),
    ),
  );
  ref.onDispose(db.close);
  return LocalPlanner(db);
});

final planProvider = StreamProvider.autoDispose.family<List<Item>, DateTime>(
  (ref, day) => ref.watch(plannerProvider).watch(day),
);
