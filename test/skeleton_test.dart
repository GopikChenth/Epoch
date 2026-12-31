import 'dart:async';
import 'package:epoch/features/tasks/presentation/tasks_screen.dart';
import 'package:epoch/features/today/domain/plan.dart';
import 'package:epoch/features/today/presentation/today_view_model.dart';
import 'package:epoch/shared/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Tasks never flashes placeholder rows before an empty day', (
    tester,
  ) async {
    final day = DateTime.utc(2027, 1, 1);
    final tasks = StreamController<List<Item>>();
    addTearDown(tasks.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tasksForDayProvider(day).overrideWith((ref) => tasks.stream),
        ],
        child: MaterialApp(
          home: TasksScreen(day: day, today: day, onSelect: (_) {}),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SkeletonPulse), findsNothing);
    expect(find.text('No tasks for this day'), findsNothing);
    tasks.add([]);
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonPulse), findsNothing);
    expect(find.text('No tasks for this day'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('skeleton loaders render cleanly at mobile and desktop widths', (
    tester,
  ) async {
    for (final width in [320.0, 1150.0]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: const [
                HabitListSkeleton(),
                GitHubActivitySkeleton(),
                GitHubProjectListSkeleton(),
                GymSetsSkeleton(),
                SizedBox(height: 600, child: AnalyticsSkeleton(habit: true)),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.bySemanticsLabel('Loading'), findsWidgets);
    }
  });
}
