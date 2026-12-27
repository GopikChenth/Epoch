import 'package:drift/native.dart';
import 'package:epoch/data/database/app_database.dart';
import 'package:epoch/features/analytics/domain/habit_analytics.dart';
import 'package:epoch/features/habits/domain/habit_history.dart';
import 'package:epoch/features/today/data/local_planner.dart';
import 'package:epoch/features/today/domain/plan.dart';
import 'package:epoch/features/today/presentation/today_view_model.dart';
import 'package:epoch/features/today/presentation/today_screen.dart';
import 'package:epoch/shared/time/day.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'consistency excludes protected dates and caps flexible completions',
    () {
      DateTime d(int n) => DateTime.utc(2026, 1, n);
      final fixed = HabitHistory(
        d(5),
        null,
        {d(5)},
        recovery: {d(6): Recovery.rest},
      );
      final weekly = HabitHistory(d(5), null, {
        d(6),
        d(7),
        d(8),
      }, options: const HabitOptions(weeklyGoal: 2));
      final stats = HabitAnalytics([fixed, weekly], d(1), d(31), d(11));
      expect(stats.completed, 3);
      expect(stats.missed, 5);
      expect(stats.count(d(8)), 1);
      expect(HabitAnalytics([weekly], d(5), d(5), d(5)).missed, 0);
    },
  );
  testWidgets('analytics covers other weekdays and switches calendar views', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 760);
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final planner = LocalPlanner(db);
    final today = calendarDay(DateTime.now());
    await tester.runAsync(() async {
      await planner.save(
        Kind.habit,
        today,
        'Run',
        options: HabitOptions(weekdays: 1 << (today.weekday % 7)),
      );
      await planner.save(Kind.task, today, 'Task');
      expect(await planner.watchHabits(today).first, hasLength(1));
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [plannerProvider.overrideWithValue(planner)],
        child: const MaterialApp(home: TodayScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Habit analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Consistency'), findsOneWidget);
    await tester.tap(find.text('Yearly'));
    await tester.pumpAndSettle();
    expect(find.text('January'), findsOneWidget);
    await tester.tap(find.text('January'));
    await tester.pumpAndSettle();
    expect(find.text('January'), findsNothing);
    expect(find.text('15'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Weekly breakdown'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Habit analytics'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
