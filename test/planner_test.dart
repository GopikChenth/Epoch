import 'dart:io';
import 'package:epoch/features/github/domain/commit_streak.dart';
import 'package:epoch/features/github/data/github.dart';
import 'package:epoch/features/github/data/github_sync.dart';
import 'package:epoch/app/epoch_app.dart';
import 'package:epoch/features/habits/domain/habit_history.dart';
import 'package:epoch/features/habits/presentation/habit_card.dart';
import 'package:epoch/features/habits/presentation/habits_screen.dart';
import 'package:epoch/shared/time/day.dart';
import 'package:drift/native.dart';
import 'package:epoch/data/database/app_database.dart';
import 'package:epoch/features/today/data/local_planner.dart';
import 'package:epoch/features/today/domain/plan.dart';
import 'package:epoch/features/today/presentation/today_screen.dart';
import 'package:epoch/features/today/presentation/today_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('GitHub clone links identify the same repository', () {
    for (final input in [
      'git@github.com:GopikChenth/Epoch.git',
      'ssh://git@github.com/GopikChenth/Epoch.git',
      'https://github.com/GopikChenth/Epoch.git',
      'GopikChenth/Epoch',
    ]) {
      expect(repositoryName(input), 'gopikchenth/epoch');
    }
    expect(repositoryName('git@example.com:GopikChenth/Epoch.git'), isNull);
    expect(repositoryName('git@github.com:GopikChenth/'), isNull);
  });
  test(
    'weekly goals count distinct days and a protected week preserves a streak',
    () {
      final start = DateTime.utc(2026, 1, 5);
      DateTime day(int n) => start.add(Duration(days: n));
      final history = HabitHistory(
        start,
        null,
        {day(0), day(2), day(5), day(7), day(12), day(14)},
        options: const HabitOptions(weeklyGoal: 3),
        recovery: {day(9): Recovery.freeze},
      );
      expect(history.streak(day(16), day(16)), 1);
      history.completed.addAll([day(17), day(18)]);
      expect(history.streak(day(18), day(18)), 2);
      expect(history.streak(day(29), day(29)), 0);
    },
  );
  test(
    'edit a habit, protect partial progress and remove the protection',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final planner = LocalPlanner(db);
      final day = DateTime.utc(2026, 1, 5);
      final next = day.add(const Duration(days: 1));
      const options = HabitOptions(target: 3);
      await planner.save(Kind.habit, day, 'Water', options: options);
      Future<Item> read() async => (await planner.watch(day).first).single;
      final item = await read();
      await planner.check(item, day, amount: 3);
      await planner.check(item, next, amount: 1);
      for (final reason in [...Recovery.values, null]) {
        await planner.save(
          Kind.habit,
          day,
          'Water',
          id: item.id,
          options: options,
          recovery: {next: reason},
        );
        final history = (await read()).history!;
        expect(history.recovery[next], reason);
        expect(history.amounts[next], 1);
        expect(history.completed, {day});
        final today = next.add(const Duration(days: 1));
        expect(history.streak(today, today), reason == null ? 0 : 1);
      }
      await planner.save(
        Kind.habit,
        day,
        'Water',
        id: item.id,
        options: const HabitOptions(weeklyGoal: 2, target: 3),
        recovery: {next: Recovery.skip},
      );
      await planner.check(await read(), next, amount: 3);
      final history = (await read()).history!;
      expect(history.recovery, isEmpty);
      expect(history.streak(next, next), 1);
    },
  );
  test('commit streak deduplicates dates and allows today to finish', () {
    final days = [28, 29, 30, 30].map((d) => DateTime.utc(2024, 2, d)).toSet();
    final today = DateTime.utc(2024, 3, 2);
    expect(CommitStreak(days, today).current, 3);
    expect(CommitStreak(days, today.add(CommitStreak.step)).current, 0);
    days.add(today.add(CommitStreak.step));
    final next = CommitStreak(days, today.add(CommitStreak.step));
    expect(next.current, 1);
    expect(next.best, 3);
  });
  test(
    'task reminder persists through completion and can be cleared',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final planner = LocalPlanner(db);
      final day = DateTime.utc(2035);
      await planner.save(
        Kind.task,
        day,
        'Review',
        timeMinutes: 540,
        options: const HabitOptions(reminder: true),
      );
      final task = (await planner.watch(day).first).single;
      expect(task.reminderMinutes, 540);
      await planner.check(task, day);
      expect((await planner.watch(day).first).single.reminderMinutes, 540);
      await planner.save(Kind.task, day, 'Review', id: task.id);
      expect((await planner.watch(day).first).single.reminderMinutes, isNull);
    },
  );

  testWidgets('track and refresh independent GitHub repositories', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var count = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          loginProvider.overrideWith((ref) async => null),
          fetchProjectProvider.overrideWithValue(
            (repo, author, branch, token) async => Project(
              isPrivate: token != null,
              author: author,
              commitDays: '{"days":[],"limited":false}',
              repo: repo,
              branch: branch ?? 'main',
              status: 'Active',
              openItems: ++count,
              refreshed: DateTime.now(),
            ),
          ),
        ],
        child: const MaterialApp(home: TodayScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('GitHub'));
    await tester.pumpAndSettle();
    for (final name in ['https://github.com/Team/First.git', 'team/second']) {
      await tester.tap(find.byTooltip('Add a project'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, name);
      if (name.startsWith('https')) {
        await tester.enterText(find.byType(TextField).last, 'alex');
      }
      await tester.tap(find.text('Track project'));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('open issues and pull requests'), findsNothing);
    Future<void> toggleProject(String name) async {
      await tester.ensureVisible(find.text(name, skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    await toggleProject('team/second');
    expect(find.text('Recent commits'), findsNothing);
    expect(find.text('Active branches'), findsOneWidget);
    expect(find.text('2 open issues and pull requests'), findsOneWidget);
    expect(find.text('0 active days in the last 30 days'), findsOneWidget);
    await toggleProject('team/second');
    expect(find.textContaining('open issues and pull requests'), findsNothing);
    await toggleProject('team/first');
    await tester.tap(find.byTooltip('Refresh team/first · main'));
    await tester.pumpAndSettle();
    expect(find.text('3 open issues and pull requests'), findsOneWidget);
    expect(find.text('@alex · Commit days'), findsOneWidget);
    expect(find.text('2 open issues and pull requests'), findsNothing);
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop tracking'));
    await tester.pumpAndSettle();
    expect((await db.select(db.projects).get()).single.repo, 'team/second');
    await tester.tap(find.byTooltip('Add a project'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'team/private');
    await tester.enterText(find.byType(TextField).at(1), 'feature/mobile');
    await tester.tap(find.text('Private repository'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Track project'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'test-only');
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    final private = (await db.select(db.projects).get()).singleWhere(
      (p) => p.isPrivate,
    );
    expect(private.branch, 'feature/mobile');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  test('measured totals and streaks respect Monday and Wednesday', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final planner = LocalPlanner(db);
    final monday = DateTime.utc(2026, 12, 21);
    final wednesday = monday.add(const Duration(days: 2));
    await planner.save(
      Kind.habit,
      monday,
      'Read',
      options: const HabitOptions(
        weekdays: 5,
        target: 10,
        unit: 'pages',
        description: 'Read before bed',
      ),
    );
    Future<Item> read(DateTime date) async =>
        (await planner.watch(date).first).single;
    expect(
      await planner.watch(monday.add(const Duration(days: 1))).first,
      isEmpty,
    );
    await planner.check(await read(monday), monday, amount: 4.5);
    final partial = await read(monday);
    expect(partial.done, isFalse);
    expect(partial.history!.amounts[monday], 4.5);
    expect(partial.history!.options.description, 'Read before bed');
    await planner.check(partial, monday, amount: 10);
    await planner.check(await read(wednesday), wednesday, amount: 11);
    final finished = await read(wednesday);
    expect(finished.history!.streak(wednesday, wednesday), 2);
    await planner.check(finished, wednesday, amount: 0);
    expect((await read(wednesday)).done, isFalse);
  });
  testWidgets('January 1 cannot redirect a December 31 check-in', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final planner = LocalPlanner(db);
    final today = calendarDay(DateTime(2026, 12, 31, 23, 48));
    await planner.save(Kind.habit, today, 'Read');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [plannerProvider.overrideWithValue(planner)],
        child: MaterialApp(home: HabitsScreen(today: today)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(of: find.byType(HabitCalendar), matching: find.text('1'))
          .hitTestable(),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('You can only log today or an earlier day.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Complete Read'));
    await tester.pumpAndSettle();
    final log = await db.select(db.habitLogs).getSingle();
    expect(log.day.toUtc(), DateTime.utc(2026, 12, 31));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('habit calendar toggles past days without changing today', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final planner = LocalPlanner(db);
    final today = calendarDay(DateTime.now());
    final previousMonday = today.subtract(Duration(days: today.weekday + 6));
    await tester.runAsync(
      () => planner.save(Kind.habit, previousMonday, 'Read'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [plannerProvider.overrideWithValue(planner)],
        child: MaterialApp(home: const TodayScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final calendar = find.descendant(
      of: find.byType(HabitCard),
      matching: find.byType(PageView),
    );
    final width = tester.getSize(calendar).width;
    await tester.drag(calendar, Offset(width * .85, 0));
    await tester.pumpAndSettle();
    String label(DateTime date) =>
        const DefaultMaterialLocalizations().formatFullDate(date);
    expect(find.text(label(today)), findsOneWidget);
    final visibleMonday = find
        .descendant(of: calendar, matching: find.text('${previousMonday.day}'))
        .hitTestable();
    expect(visibleMonday, findsOneWidget);
    await tester.drag(calendar, Offset(width * .85, 0));
    await tester.pumpAndSettle();
    final beforeStart = previousMonday.subtract(const Duration(days: 7));
    await tester.tap(
      find
          .descendant(of: calendar, matching: find.text('${beforeStart.day}'))
          .hitTestable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark complete'));
    await tester.pumpAndSettle();
    final backdated = await planner.watch(beforeStart).first;
    expect(backdated.single.done, isTrue);
    expect(backdated.single.history!.firstDay, beforeStart);
    for (final offset in [1, 2, 0, 1]) {
      final date = beforeStart.add(Duration(days: offset));
      await tester.tap(
        find
            .descendant(of: calendar, matching: find.text('${date.day}'))
            .hitTestable(),
      );
      await tester.pumpAndSettle();
    }
    expect((await planner.watch(today).first).single.history!.completed, {
      beforeStart.add(const Duration(days: 2)),
    });
    expect(find.text(label(today)), findsOneWidget);
    expect(find.byTooltip('Complete Read'), findsOneWidget);
    await tester.drag(calendar, Offset(-width * .85, 0));
    await tester.pumpAndSettle();
    await tester.tap(visibleMonday);
    await tester.pumpAndSettle();
    expect(find.text(label(today)), findsOneWidget);
    expect((await planner.watch(previousMonday).first).single.done, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  test('v5 projects keep history and accept a second branch', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute(
            'CREATE TABLE projects(repo TEXT PRIMARY KEY,branch TEXT,status TEXT,open_items INTEGER,pushed INTEGER,refreshed INTEGER,author TEXT,commit_days TEXT)',
          );
          sqlite.execute(
            "INSERT INTO projects VALUES('a/b','main','Active',0,NULL,10,'alex','{}')",
          );
          sqlite.execute(
            'CREATE TABLE habits(id INTEGER PRIMARY KEY, first_day INTEGER)',
          );
          sqlite.execute('CREATE TABLE habit_logs(habit INTEGER, day INTEGER)');
          sqlite.execute(
            'CREATE TABLE tasks(id INTEGER PRIMARY KEY, title TEXT, day INTEGER, done INTEGER, reminder_minutes INTEGER)',
          );
          sqlite.execute('PRAGMA user_version = 5');
        },
      ),
    );
    addTearDown(db.close);
    final project = await db.select(db.projects).getSingle();
    expect(project.author, 'alex');
    expect(project.commitDays, '{}');
    await db.into(db.projects).insert(project.copyWith(branch: 'feature/test'));
    await db.delete(db.projects).delete(project);
    expect((await db.select(db.projects).getSingle()).branch, 'feature/test');
  });
  test('v1 habits and checks survive adding optional habit times', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute(
            'CREATE TABLE habits(id INTEGER PRIMARY KEY, title TEXT, first_day INTEGER)',
          );
          sqlite.execute(
            'CREATE TABLE habit_logs(habit INTEGER, day INTEGER, PRIMARY KEY(habit,day))',
          );
          sqlite.execute(
            'CREATE TABLE tasks(id INTEGER PRIMARY KEY, title TEXT, day INTEGER, done INTEGER)',
          );
          sqlite.execute("INSERT INTO habits VALUES(1,'Read',0)");
          sqlite.execute('INSERT INTO habit_logs VALUES(1,0)');
          sqlite.execute('PRAGMA user_version = 1');
        },
      ),
    );
    addTearDown(db.close);
    final plan = LocalPlanner(db);
    final date = DateTime.utc(1970);
    final original = (await plan.watch(date).first).single;
    expect(original.history!.timeMinutes, isNull);
    expect(original.done, isTrue);
    await plan.save(
      Kind.habit,
      date,
      original.title,
      id: original.id,
      timeMinutes: 120,
    );
    final updated = (await plan.watch(date).first).single;
    expect(updated.history!.timeMinutes, 120);
    expect(updated.done, isTrue);
  });
  test(
    'habits repeat, tasks stay dated and progress survives restart',
    () async {
      final dir = await Directory.systemTemp.createTemp('epoch_test');
      final file = File('${dir.path}/test.db');
      final day = DateTime.utc(2026, 12, 31);
      final next = day.add(const Duration(days: 1));
      var db = AppDatabase(NativeDatabase(file));
      addTearDown(() async {
        await db.close();
        await file.delete();
        await dir.delete();
      });
      var p = LocalPlanner(db);
      await p.save(Kind.habit, day, 'Read', timeMinutes: 90);
      await p.save(Kind.task, day, 'Shop');
      final yesterday = day.subtract(const Duration(days: 1));
      for (final i in await p.watch(day).first) {
        await p.check(i, day);
      }
      await p.check((await p.watch(day).first).first, yesterday);
      await db.close();
      db = AppDatabase(NativeDatabase(file));
      p = LocalPlanner(db);
      final items = await p.watch(day).first;
      expect(items.length, 2);
      expect(items.first.history!.timeMinutes, 90);
      expect(items.first.history!.streak(next, next), 2);
      final past = (await p.watch(yesterday).first).single;
      expect(past.done, isTrue);
      await p.check(past, yesterday);
      expect((await p.watch(yesterday).first).single.done, isFalse);
      expect((await p.watch(day).first).first.done, isTrue);
      expect(items.every((i) => i.done), isTrue);
      expect((await p.watch(next).first).single.done, isFalse);
      expect(
        await p.watch(yesterday.subtract(const Duration(days: 1))).first,
        isEmpty,
      );
      await p.remove(items.first);
      expect(await db.select(db.habitLogs).get(), isEmpty);
    },
  );

  testWidgets(
    'Android task overview selects dates and survives tablet resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final planner = LocalPlanner(db);
      final tomorrow = calendarDay(DateTime.now()).add(const Duration(days: 1));
      await planner.save(
        Kind.task,
        tomorrow,
        'Review agenda',
        timeMinutes: 600,
        options: const HabitOptions(reminder: true),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [plannerProvider.overrideWithValue(planner)],
          child: MaterialApp(
            theme: epochTheme(
              Brightness.light,
            ).copyWith(platform: TargetPlatform.android),
            home: const TodayScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Next day'));
      await tester.pumpAndSettle();
      expect(find.text('0 of 1 completed'), findsOneWidget);
      expect(find.text('Review agenda'), findsOneWidget);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Habits'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          const DefaultMaterialLocalizations().formatFullDate(
            tomorrow.subtract(const Duration(days: 1)),
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(NavigationDestination, 'Tasks'));
      await tester.pumpAndSettle();
      expect(find.text('Review agenda'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous day'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Task overview'));
      await tester.pumpAndSettle();
      expect(find.text('0 of 0 completed'), findsOneWidget);
      expect(find.text('No pending reminders'), findsOneWidget);
      await tester.tap(find.byTooltip('Next day'));
      await tester.pumpAndSettle();
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('10:00 AM'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous day'));
      await tester.pumpAndSettle();
      expect(find.text('0 of 0 completed'), findsOneWidget);
      tester
          .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
          .onDateChanged(tomorrow);
      await tester.pumpAndSettle();
      expect(find.text('Reminders'), findsOneWidget);
      expect(find.text('Review agenda'), findsOneWidget);
      await tester.tap(find.textContaining('View tasks'));
      await tester.pumpAndSettle();
      expect(find.text('Review agenda'), findsOneWidget);
      tester.view.physicalSize = const Size(1100, 720);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Collapse sidebar'), findsOneWidget);
      expect(find.text('Task overview'), findsOneWidget);
      expect(find.text('0 of 1 completed'), findsOneWidget);
      tester.view.physicalSize = const Size(320, 720);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Review agenda'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Windows sidebar keeps selection when collapsed and resized', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [plannerProvider.overrideWithValue(LocalPlanner(db))],
        child: MaterialApp(
          theme: epochTheme(
            Brightness.dark,
          ).copyWith(platform: TargetPlatform.windows),
          home: const TodayScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Habit overview'), findsOneWidget);
    expect(find.byTooltip('Habit analytics'), findsNothing);
    expect(
      tester.getCenter(find.text('Habit overview')).dx,
      greaterThan(tester.getCenter(find.text('Habits').last).dx),
    );
    await tester.tap(find.text('Yearly'));
    await tester.pumpAndSettle();
    expect(find.text('Consistency'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Tasks'));
    await tester.pump();
    final pages = tester.widget<PageView>(find.byType(PageView).first);
    expect(pages.controller!.page, 0);
    expect(find.text('Habit overview'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add a task'), findsOneWidget);
    expect(find.text('Task overview'), findsOneWidget);
    expect(find.text('0 of 0 completed'), findsOneWidget);
    final tomorrow = calendarDay(DateTime.now()).add(const Duration(days: 1));
    await LocalPlanner(db).save(Kind.task, tomorrow, 'Review agenda');
    tester
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .onDateChanged(tomorrow);
    await tester.pumpAndSettle();
    expect(find.text('Review agenda'), findsOneWidget);
    expect(find.text('0 of 1 completed'), findsOneWidget);
    await tester.tap(find.text('Review agenda'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 completed'), findsOneWidget);
    final sidebar = find.byKey(const ValueKey('desktop-sidebar'));
    List<Offset> iconPositions() => [
      for (final icon in [
        Icons.menu_rounded,
        Icons.checklist_rounded,
        Icons.repeat_rounded,
        Icons.code_rounded,
        Icons.settings_rounded,
      ])
        tester.getCenter(
          find.descendant(of: sidebar, matching: find.byIcon(icon)),
        ),
    ];
    final initialPositions = iconPositions();
    final fullSize = tester.getSize(sidebar);
    final pageWidth = tester.getSize(find.byType(PageView).first).width;
    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final midway = tester.getSize(sidebar);
    expect(midway.width, lessThan(fullSize.width));
    expect(midway.height, fullSize.height);
    expect(iconPositions(), initialPositions);
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebar).width, lessThan(midway.width));
    expect(tester.getSize(sidebar).height, fullSize.height);
    expect(iconPositions(), initialPositions);
    expect(
      tester.getSize(find.byType(PageView).first).width,
      greaterThan(pageWidth),
    );
    expect(find.byTooltip('Tasks'), findsOneWidget);
    await tester.tap(find.byTooltip('Expand sidebar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(iconPositions(), initialPositions);
    await tester.pumpAndSettle();
    expect(iconPositions(), initialPositions);
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Tasks')).selected,
      isTrue,
    );
    tester.view.physicalSize = const Size(640, 720);
    await tester.pumpAndSettle();
    expect(find.text('Habit overview'), findsNothing);
    expect(find.text('Task overview'), findsOneWidget);
    expect(find.byTooltip('Add a task'), findsOneWidget);
    await tester.tap(find.byTooltip('Habits'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add a habit'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  for (final width in [320.0, 1150.0]) {
    testWidgets('add and check a habit at width $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 850);
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [plannerProvider.overrideWithValue(LocalPlanner(db))],
          child: MaterialApp(
            theme: epochTheme(width < 800 ? Brightness.light : Brightness.dark),
            home: const TodayScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add a habit'));
      await tester.pumpAndSettle();
      final monday = find.byTooltip('Monday');
      final fields = find.byType(TextField);
      expect(
        tester.getTopLeft(fields.at(1)).dy -
            tester.getBottomLeft(fields.first).dy,
        closeTo(16, .01),
      );
      expect(
        tester.getTopLeft(find.text('Repeat')).dy -
            tester.getBottomLeft(fields.at(1)).dy,
        closeTo(16, .01),
      );
      OutlinedBorder shapeOf(String day) => tester
          .widget<TextButton>(
            find.descendant(
              of: find.byTooltip(day),
              matching: find.byType(TextButton),
            ),
          )
          .style!
          .shape!
          .resolve({})!;
      BorderRadiusGeometry corners(String day) =>
          (shapeOf(day) as RoundedRectangleBorder).borderRadius;
      expect(corners('Wednesday'), BorderRadius.zero);
      Rect buttonRect(String day) => tester.getRect(
        find.descendant(
          of: find.byTooltip(day),
          matching: find.byType(TextButton),
        ),
      );
      expect(
        buttonRect('Wednesday').left - buttonRect('Tuesday').right,
        closeTo(2, .01),
      );
      await tester.tap(find.byTooltip('Tuesday'));
      await tester.pumpAndSettle();
      expect(
        buttonRect('Wednesday').left - buttonRect('Tuesday').right,
        closeTo(4, .01),
      );
      expect(shapeOf('Monday'), isA<CircleBorder>());
      expect(
        corners('Wednesday'),
        BorderRadius.horizontal(left: Radius.circular(24)),
      );
      expect(
        corners('Sunday'),
        BorderRadius.horizontal(right: Radius.circular(24)),
      );
      await tester.tap(find.byTooltip('Tuesday'));
      await tester.pumpAndSettle();
      final start = tester.getRect(monday);
      await tester.tap(monday);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.getRect(monday).top, lessThan(start.top));
      expect(tester.getRect(monday).width, greaterThan(start.width));
      await tester.pumpAndSettle();
      expect(tester.getRect(monday), start);
      await tester.tap(monday);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('title')), 'Read');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Read'), findsOneWidget);
      await tester.tap(find.byTooltip('Complete Read'));
      await tester.pumpAndSettle();
      expect(find.text('1/1'), findsOneWidget);
      await tester.tap(find.byTooltip('Stats for Read'));
      await tester.pumpAndSettle();
      expect(find.text('1 day'), findsNWidgets(2));
      expect(find.text('Total completions'), findsOneWidget);
      expect(find.text('Consistency'), findsOneWidget);
      expect(find.text('Weekly progress'), findsOneWidget);
      expect(find.byTooltip('Edit habit'), findsOneWidget);
      expect(find.byTooltip('Delete habit'), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      final fab = find.byType(FloatingActionButton);
      expect(tester.getSize(fab), const Size.square(56));
      final fabPosition = tester.getCenter(fab);
      final destination = width >= 980 ? ListTile : NavigationDestination;
      expect(find.widgetWithText(destination, 'Tasks'), findsOneWidget);
      await tester.tap(fab);
      await tester.pumpAndSettle();
      expect(find.text('Add habit'), findsOneWidget);
      final close = find.widgetWithIcon(FloatingActionButton, Icons.add);
      expect(tester.getCenter(close), fabPosition);
      expect(
        tester.widget<FloatingActionButton>(close).tooltip,
        'Close add window',
      );
      expect(
        tester
            .widget<AnimatedRotation>(
              find.descendant(
                of: close,
                matching: find.byType(AnimatedRotation),
              ),
            )
            .turns,
        .125,
      );
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.text('Add habit'), findsNothing);
      await tester.drag(
        find.descendant(
          of: find.byType(PageView).first,
          matching: find.text('Habits'),
        ),
        Offset(width * .75, 0),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(fab, findsOneWidget);
      expect(tester.getCenter(fab), fabPosition);
      await tester.pumpAndSettle();
      expect(find.text('Read'), findsNothing);
      expect(tester.getCenter(fab), fabPosition);
      await tester.tap(find.byTooltip('Add a task'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Shop');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text(width < 980 ? '0 of 1 completed' : '0/1'),
        findsOneWidget,
      );
      expect(find.text('Shop'), findsOneWidget);
      await tester.tap(find.widgetWithText(destination, 'Habits'));
      await tester.pumpAndSettle();
      expect(find.text('Shop'), findsNothing);
      expect(find.text('1/1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
