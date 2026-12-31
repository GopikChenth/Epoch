import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:epoch/features/github/data/github_sync.dart';
import 'package:epoch/data/database/app_database.dart';
import 'package:epoch/features/analytics/domain/habit_analytics.dart';
import 'package:epoch/features/github/data/github.dart';
import 'package:epoch/features/habits/domain/habit_history.dart';
import 'package:epoch/features/settings/backup.dart';
import 'package:epoch/features/today/data/local_planner.dart';
import 'package:epoch/features/today/domain/plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'linked commits respect author, manual undo, schedule and recovery',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      DateTime d(int n) => DateTime.utc(2026, 1, n);
      await LocalPlanner(db).save(
        Kind.habit,
        d(5),
        'Code',
        options: const HabitOptions(weekdays: 15),
      );
      final habit = await db.select(db.habits).getSingle();
      await db
          .into(db.habitLogs)
          .insert(
            HabitLogsCompanion.insert(
              habit: habit.id,
              day: d(7),
              recovery: const Value('rest'),
            ),
          );
      final p = Project(
        repo: 'team/app',
        branch: 'main',
        status: 'Active',
        isPrivate: false,
        openItems: 0,
        refreshed: d(11),
        commitDays: jsonEncode({
          'days': [5, 6, 7, 8, 9].map((n) => d(n).toIso8601String()).toList(),
          'contributors': {
            'alex': [5, 6, 7, 9].map((n) => d(n).toIso8601String()).toList(),
          },
        }),
      );
      await storeProject(db, p);
      await db
          .into(db.codingLinks)
          .insert(
            CodingLinksCompanion.insert(
              repo: p.repo,
              branch: p.branch,
              habit: habit.id,
              login: 'Alex',
              since: d(6),
            ),
          );
      await applyActivity(db, p, d(11));
      final logs = await db.select(db.habitLogs).get();
      expect(logs.map((l) => l.day.toUtc()).toSet(), {d(6), d(7)});
      await db
          .delete(db.habitLogs)
          .delete(logs.singleWhere((l) => l.day.toUtc() == d(6)));
      await applyActivity(db, p, d(11));
      expect((await db.select(db.habitLogs).getSingle()).recovery, 'rest');
      await db.delete(db.projects).delete(p);
      expect(await db.select(db.codingLinks).get(), isEmpty);
    },
  );
  test('v7 migrates to v8 with tasks_day_idx and habits_first_day_idx', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute(
            'CREATE TABLE habits(id INTEGER PRIMARY KEY, title TEXT, first_day INTEGER, time_minutes INTEGER, description TEXT, weekdays INTEGER, target REAL, unit TEXT, reminder INTEGER, weekly_goal INTEGER)',
          );
          sqlite.execute(
            'CREATE TABLE habit_logs(habit INTEGER, day INTEGER, amount REAL, recovery TEXT, PRIMARY KEY(habit, day))',
          );
          sqlite.execute(
            'CREATE TABLE tasks(id INTEGER PRIMARY KEY, title TEXT, day INTEGER, done INTEGER, reminder_minutes INTEGER)',
          );
          sqlite.execute(
            'CREATE TABLE projects(repo TEXT, branch TEXT, is_private INTEGER, author TEXT, commit_days TEXT, status TEXT, open_items INTEGER, pushed INTEGER, refreshed INTEGER, PRIMARY KEY(repo, branch))',
          );
          sqlite.execute('PRAGMA user_version = 7');
        },
      ),
    );
    addTearDown(db.close);
    final indexes = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND name IN ('tasks_day_idx', 'habits_first_day_idx')",
        )
        .get();
    expect(indexes.map((row) => row.read<String>('name')).toSet(), {
      'tasks_day_idx',
      'habits_first_day_idx',
    });
  });

  test(
    'LocalPlanner separates habit and task streams and caches habit reads',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final planner = LocalPlanner(db);
      final monday = DateTime.utc(2026, 1, 5);
      final tuesday = monday.add(const Duration(days: 1));
      await planner.save(Kind.habit, monday, 'Read');
      await planner.save(Kind.task, monday, 'Buy milk');

      final habitsEmissions = <List<Item>>[];
      final sub = planner.watchHabitsForDay(monday).listen(habitsEmissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      expect(habitsEmissions, hasLength(1));
      expect(habitsEmissions.single.single.title, 'Read');

      // Toggling a task must not trigger a habit stream emission.
      final task = (await planner.watchTasks(monday).first).single;
      await planner.check(task, monday);
      await pumpEventQueue();
      expect(habitsEmissions, hasLength(1));

      // Reading another day shares the cached habit list without dropping Monday.
      expect(
        (await planner.watchHabitsForDay(tuesday).first).single.title,
        'Read',
      );
      expect(await planner.watchTasks(tuesday).first, isEmpty);
    },
  );

  test('HabitAnalytics scopes activity to range and computes dailyCounts', () {
    DateTime d(int n) => DateTime.utc(2026, 1, n);
    final habit = HabitHistory(d(1), null, {d(2), d(5), d(15)});
    final stats = HabitAnalytics([habit], d(5), d(10), d(20));
    expect(stats.count(d(2)), 0);
    expect(stats.count(d(5)), 1);
    expect(stats.count(d(15)), 0);
    expect(HabitAnalytics.dailyCounts([habit], d(12), d(20)), [
      0,
      0,
      0,
      1,
      0,
      0,
      0,
    ]);
  });

  test(
    'GitHubClient reuses ETag/304, skips unchanged commits, and syncs incrementally',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      var pushedAt = '2026-01-10T10:00:00Z';
      var etag = '"v1"';
      var commitsPayload = [
        {
          'sha': '123456789',
          'author': {'login': 'Alex'},
          'commit': {
            'message': 'Ship update',
            'author': {'date': '2026-01-10T09:00:00Z'},
          },
        },
      ];
      final requests = <String>[];
      String? lastSince;
      String? lastIfNoneMatch;

      server.listen((req) async {
        requests.add(req.uri.path);
        if (req.uri.path == '/repos/team/app') {
          lastIfNoneMatch = req.headers.value(HttpHeaders.ifNoneMatchHeader);
          if (lastIfNoneMatch == etag) {
            req.response.statusCode = HttpStatus.notModified;
            await req.response.close();
            return;
          }
          req.response.headers.set(HttpHeaders.etagHeader, etag);
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode({
              'default_branch': 'main',
              'private': false,
              'archived': false,
              'disabled': false,
              'open_issues_count': 2,
              'pushed_at': pushedAt,
            }),
          );
        } else if (req.uri.path == '/repos/team/app/commits') {
          lastSince = req.uri.queryParameters['since'];
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(commitsPayload));
        } else {
          req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      });

      final client = GitHubClient(
        baseUri: Uri.http('${server.address.address}:${server.port}', ''),
      );
      addTearDown(client.close);

      // First fetch for known branch hits /repos and /commits.
      final first = await client.fetch('team/app', null, 'main', null);
      expect(
        requests,
        containsAll(['/repos/team/app', '/repos/team/app/commits']),
      );
      expect(lastSince, isNull);
      expect(first.openItems, 2);
      expect(
        jsonDecode(first.commitDays!)['recent'][0]['message'],
        'Ship update',
      );
      expect(activityDays(first, 'alex'), hasLength(1));
      expect(activityDays(first, 'someone-else'), isEmpty);

      // Second fetch sends If-None-Match, gets 304, skips /commits entirely.
      requests.clear();
      final second = await client.fetch('team/app', null, 'main', null);
      expect(lastIfNoneMatch, '"v1"');
      expect(requests, ['/repos/team/app']);
      expect(identical(second.commitDays, first.commitDays), isTrue);

      // Third fetch after push sends `since` and merges with existing commit days.
      requests.clear();
      pushedAt = '2026-01-12T10:00:00Z';
      etag = '"v2"';
      commitsPayload = [
        {
          'commit': {
            'author': {'date': '2026-01-12T09:00:00Z'},
          },
        },
      ];
      final third = await client.fetch('team/app', null, 'main', null);
      expect(requests, ['/repos/team/app', '/repos/team/app/commits']);
      expect(lastSince, isNotNull);
      final mergedDays = (jsonDecode(third.commitDays!)['days'] as List)
          .cast<String>();
      expect(mergedDays, hasLength(2));

      // Evicting team/app must not evict team/app-web.
      client.seed(
        Project(
          isPrivate: false,
          repo: 'team/app-web',
          branch: 'main',
          status: 'Active',
          openItems: 0,
          refreshed: DateTime.now(),
          commitDays: '{"days":[],"limited":false}',
        ),
      );
      client.evict('team/app');
      requests.clear();
      await client.fetch('team/app', null, 'main', null);
      expect(lastIfNoneMatch, isNull);
    },
  );

  test('v12 migrates to v13 with gym_sets_day_idx', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute(
            'CREATE TABLE habits(id INTEGER PRIMARY KEY, title TEXT, first_day INTEGER, time_minutes INTEGER, description TEXT, weekdays INTEGER, target REAL, unit TEXT, reminder INTEGER, weekly_goal INTEGER)',
          );
          sqlite.execute(
            'CREATE TABLE habit_logs(habit INTEGER, day INTEGER, amount REAL, recovery TEXT, PRIMARY KEY(habit, day))',
          );
          sqlite.execute(
            'CREATE TABLE tasks(id INTEGER PRIMARY KEY, title TEXT, day INTEGER, done INTEGER, reminder_minutes INTEGER)',
          );
          sqlite.execute(
            'CREATE TABLE projects(repo TEXT, branch TEXT, is_private INTEGER, author TEXT, commit_days TEXT, status TEXT, open_items INTEGER, pushed INTEGER, refreshed INTEGER, PRIMARY KEY(repo, branch))',
          );
          sqlite.execute(
            'CREATE TABLE coding_links(login TEXT, repo TEXT, branch TEXT, habit INTEGER, since INTEGER, applied TEXT, PRIMARY KEY(repo, branch))',
          );
          sqlite.execute(
            'CREATE TABLE gym_sets(id INTEGER PRIMARY KEY, day TEXT, exercise TEXT, kg REAL, reps INTEGER)',
          );
          sqlite.execute(
            'CREATE TABLE gym_routines(id INTEGER PRIMARY KEY, name TEXT, exercises TEXT)',
          );
          sqlite.execute('PRAGMA user_version = 12');
        },
      ),
    );
    addTearDown(db.close);
    final indexes = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'gym_sets_day_idx'",
        )
        .get();
    expect(indexes.map((row) => row.read<String>('name')).toList(), [
      'gym_sets_day_idx',
    ]);
  });

  test('EpochBackup encodeAsync and decodeAsync round-trip in an isolate', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.gymSets)
        .insert(
          GymSetsCompanion.insert(
            day: '2026-01-01',
            exercise: 'Press',
            kg: 40,
            reps: 5,
          ),
        );
    final bytes = await (await EpochBackup.capture(db)).encodeAsync();
    final decoded = await EpochBackup.decodeAsync(bytes);
    expect(decoded.sets!.single.exercise, 'Press');
    expect(decoded.sets!.single.kg, 40);
  });

  test('EpochBackup encodeAsync and decodeAsync reject invalid data', () async {
    expect(
      () => EpochBackup.decodeAsync(utf8.encode('{"format":"wrong"}')),
      throwsFormatException,
    );
  });
}
