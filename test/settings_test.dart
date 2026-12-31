import 'dart:convert';
import 'package:drift/native.dart';
import 'package:epoch/app/epoch_app.dart';
import 'package:epoch/data/database/app_database.dart';
import 'package:epoch/features/settings/backup.dart';
import 'package:epoch/features/settings/preferences.dart';
import 'package:epoch/features/settings/settings_screen.dart';
import 'package:epoch/features/today/data/local_planner.dart';
import 'package:epoch/features/today/domain/plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('lock hides planner after cancellation and on backgrounding', (
    tester,
  ) async {
    preferences.lock = true;
    addTearDown(() => preferences.lock = false);
    var allow = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LockGate(
          authenticate: () async => allow,
          child: const Text('Private planner'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Private planner'), findsNothing);
    expect(find.text('Verification failed or cancelled.'), findsOneWidget);
    allow = true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Private planner'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Private planner'), findsNothing);
    expect(find.text('Epoch is locked'), findsOneWidget);
  });
  test('restore replaces planner data and preserves linked branches', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final planner = LocalPlanner(db);
    final d = DateTime.utc(2026, 1, 1);
    await planner.save(Kind.habit, d, 'Code');
    final habit = (await planner.watch(d).first).single;
    await planner.check(habit, d);
    await planner.save(Kind.task, d, 'Plan');
    await db
        .into(db.projects)
        .insert(
          Project(
            repo: 'team/app',
            branch: 'main',
            status: 'Active',
            isPrivate: true,
            refreshed: d,
            openItems: 1,
            commitDays: '{"days":[]}',
          ),
        );
    await db
        .into(db.codingLinks)
        .insert(
          CodingLinksCompanion.insert(
            login: 'dev',
            repo: 'team/app',
            branch: 'main',
            habit: habit.id,
            since: d,
          ),
        );
    final bytes = (await EpochBackup.capture(db)).encode();
    final backup = EpochBackup.decode(bytes);
    await planner.remove(habit);
    await planner.save(Kind.task, d, 'Extra');
    await backup.replaceData(db);
    expect((await planner.watch(d).first).map((t) => t.title), [
      'Code',
      'Plan',
    ]);
    expect((await db.select(db.habitLogs).getSingle()).day.toUtc(), d);
    expect((await db.select(db.codingLinks).getSingle()).habit, habit.id);
    final broken = jsonDecode(utf8.decode(bytes));
    broken['habits'] = [];
    expect(
      () => EpochBackup.decode(utf8.encode(jsonEncode(broken))),
      throwsFormatException,
    );
    expect((await db.select(db.habits).getSingle()).title, 'Code');
  });
  test('AMOLED uses black and dynamic color overrides custom accents', () {
    addTearDown(() {
      preferences.mode = Appearance.system;
      preferences.dynamicColors = false;
    });
    preferences.mode = Appearance.amoled;
    preferences.dynamicColors = true;
    final system = ColorScheme.fromSeed(
      seedColor: Colors.green,
      brightness: Brightness.dark,
    );
    final theme = epochTheme(Brightness.dark, system: system);
    expect(theme.scaffoldBackgroundColor, Colors.black);
    expect(theme.colorScheme.primary, system.primary);
  });
  testWidgets('compact settings can reach backup actions', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 680);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: SettingsScreen())),
      ),
    );
    expect(find.text('Material You'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Restore backup'), 300);
    await tester.pumpAndSettle();
    expect(find.text('Restore backup'), findsOneWidget);
  });
}
