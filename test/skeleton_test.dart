import 'package:epoch/shared/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
                TaskListSkeleton(),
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
