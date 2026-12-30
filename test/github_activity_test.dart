import 'package:epoch/data/database/app_database.dart';
import 'package:epoch/features/github/data/github_sync.dart';
import 'package:epoch/features/github/data/contribution_calendar.dart';
import 'package:epoch/features/github/presentation/github_activity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Signed-in heatmap switches from profile to all branches', (
    tester,
  ) async {
    final today = DateTime.utc(2026, 12, 30);
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          loginProvider.overrideWith((ref) async => 'alex'),
          calendarProvider.overrideWith(
            (ref, key) async => ContributionCalendar()
              ..first = today.subtract(const Duration(days: 364))
              ..counts[today] = key.branches ? 7 : 3
              ..levels[today] = 3,
          ),
        ],
        child: MaterialApp(
          home: Scaffold(body: ActivityOverview(const [], today)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Today · 3 contributions'), findsOneWidget);
    await tester.tap(find.text('All branches'));
    await tester.pumpAndSettle();
    expect(find.text('Today · 7 commits'), findsOneWidget);
  });
  testWidgets('Dark heatmap supports inspecting days at phone width', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final today = DateTime.utc(2026, 12, 30);
    final projects = List.generate(
      26,
      (i) => Project(
        repo: 'team/r$i',
        branch: 'main',
        isPrivate: false,
        status: 'Active',
        openItems: 0,
        refreshed: today,
        commitDays: i < 2
            ? '{"days":["2026-12-29T00:00:00.000Z"]}'
            : '{"days":[]}',
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [loginProvider.overrideWith((ref) async => null)],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(body: ActivityOverview(projects, today)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.bySemanticsLabel(RegExp('upcoming')), findsNWidgets(3));
    expect(find.text('Today · 0 active branches'), findsOneWidget);
    await tester.tap(
      find.bySemanticsLabel(RegExp('December 29.*2 active branches')).first,
    );
    await tester.pump();
    expect(find.textContaining('· 2 active branches'), findsOneWidget);
  });
}
