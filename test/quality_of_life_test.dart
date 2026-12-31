import 'dart:io';
import 'package:drift/native.dart';
import 'package:epoch/data/database/app_database.dart';
import 'package:epoch/features/github/data/github_sync.dart';
import 'package:epoch/features/settings/backup.dart';
import 'package:epoch/features/settings/scheduled_backups.dart';
import 'package:epoch/features/today/data/local_planner.dart';
import 'package:epoch/features/today/domain/plan.dart';
import 'package:epoch/features/today/presentation/today_screen.dart';
import 'package:epoch/features/today/presentation/today_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime.utc(2026, 1, 1);
  late AppDatabase db;
  late LocalPlanner planner;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    planner = LocalPlanner(db);
  });
  tearDown(() => db.close());
  Project project() => Project(
    repo: 'team/app',
    branch: 'main',
    status: 'Active',
    isPrivate: false,
    openItems: 0,
    refreshed: day,
  );
  test(
    'Undo restores original habit, logs, coding links and completed tasks',
    () async {
      await planner.save(Kind.habit, day, 'Code');
      final habit = (await planner.watchHabitsForDay(day).first).single;
      await planner.check(habit, day);
      await storeProject(db, project());
      await db
          .into(db.codingLinks)
          .insert(
            CodingLinksCompanion.insert(
              login: 'user',
              repo: 'team/app',
              branch: 'main',
              habit: habit.id,
              since: day,
            ),
          );
      final restore = await planner.remove(habit);
      expect(await db.select(db.habitLogs).get(), isEmpty);
      await restore();
      expect((await db.select(db.codingLinks).getSingle()).habit, habit.id);
      expect((await planner.watchHabitsForDay(day).first).single.done, isTrue);
      await planner.save(Kind.task, day, 'Review');
      final task = (await planner.watchTasks(day).first).single;
      await planner.check(task, day);
      await (await planner.remove(task))();
      expect((await planner.watchTasks(day).first).single.done, isTrue);
    },
  );
  test('Archive survives stale sync and backup rotation', () async {
    final p = project();
    await storeProject(db, p);
    await setProjectArchived(db, p, true);
    await storeProject(db, p, previous: p);
    final folder = await Directory.systemTemp.createTemp('epoch-qol');
    addTearDown(() => folder.delete(recursive: true));
    for (int i = 0; i < 9; i++) {
      await saveDaily(db, folder, day.add(Duration(days: i)));
    }
    final files = await savedBackups(folder);
    expect(files, hasLength(7));
    expect(files.first.path, endsWith('2026-01-09.json'));
    final data = EpochBackup.decode(await files.first.readAsBytes());
    expect(data.projects.single.archived, isTrue);
    await data.replaceData(db);
    await setProjectArchived(db, p, false);
    expect((await db.select(db.projects).getSingle()).archived, isFalse);
  });
  testWidgets('Search includes dated tasks and long press opens quick add', (
    tester,
  ) async {
    await planner.save(Kind.task, day, 'Quarterly review');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: TodayScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search Epoch'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'QUARTER');
    await tester.pumpAndSettle();
    expect(find.text('Quarterly review'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();
    expect(find.text('Add task'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
