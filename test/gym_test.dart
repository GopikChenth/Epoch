import 'package:drift/native.dart';
import 'package:epoch/data/database/app_database.dart';
import 'package:epoch/features/gym/gym_screen.dart';
import 'package:epoch/features/settings/backup.dart';
import 'package:epoch/features/settings/preferences.dart';
import 'package:epoch/features/today/presentation/today_screen.dart';
import 'package:epoch/features/today/presentation/today_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Gym opens from Habits and returns with the saved set count', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    addTearDown(() => preferences.advancedGym = false);
    Future<void> openPlanner() async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: TodayScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    await openPlanner();
    expect(find.text('Gym'), findsNothing);
    preferences.advancedGym = true;
    await openPlanner();
    expect(find.text('No habits for this day'), findsNothing);
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add set'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Squat');
    await tester.enterText(find.byType(TextFormField).last, '8');
    await tester.tap(find.text('Save set'));
    await tester.pumpAndSettle();
    expect(find.text('Squat'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 exercise · 1 set'), findsOneWidget);
    preferences.advancedGym = false;
    await openPlanner();
    expect(find.text('Gym'), findsNothing);
    expect((await db.select(db.gymSets).getSingle()).exercise, 'Squat');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('routine uses previous values, starts rest and shows history', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final today = DateTime.utc(2026, 1, 2);
    await tester.runAsync(() async {
      await db
          .into(db.gymSets)
          .insert(
            GymSetsCompanion.insert(
              day: '2026-01-01',
              exercise: 'Squat',
              kg: 50,
              reps: 8,
            ),
          );
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: GymScreen(day: today, today: today),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    await tap('New routine');
    await tester.enterText(find.byType(TextFormField), 'Legs');
    await tap('Add exercise');
    await tester.enterText(find.byType(TextField).last, 'Squat');
    await tester.pumpAndSettle();
    await tap('Squat');
    await tap('Save routine');
    await tap('Squat');
    expect(find.text('Last workout · 50 kg × 8'), findsOneWidget);
    await tap('Save set');
    expect(find.text('50 kg × 8'), findsOneWidget);
    await tap('+30s');
    await tap('Skip');
    await tester.tap(find.byTooltip('Workout history'));
    await tester.pumpAndSettle();
    await tap('Best reps');
    expect(find.text('8 reps'), findsNWidgets(2));
    await tap('1 exercise · 1 set');
    expect(find.text('Workout'), findsOneWidget);
    expect(find.text('Rest 1:30'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  test('backup restores workout sets and routines', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.gymSets)
        .insert(
          GymSetsCompanion.insert(
            day: '2026-01-01',
            exercise: 'Row',
            kg: 22.5,
            reps: 10,
          ),
        );
    await db
        .into(db.gymRoutines)
        .insert(
          GymRoutinesCompanion.insert(name: 'Pull', exercises: '["Row"]'),
        );
    final backup = EpochBackup.decode((await EpochBackup.capture(db)).encode());
    await db.delete(db.gymRoutines).go();
    await db.delete(db.gymSets).go();
    await backup.replaceData(db);
    expect((await db.select(db.gymRoutines).getSingle()).name, 'Pull');
    expect((await db.select(db.gymSets).getSingle()).kg, 22.5);
  });
}
