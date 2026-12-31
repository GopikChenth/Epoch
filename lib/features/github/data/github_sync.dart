import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';
import '../../../data/database/app_database.dart';
import '../../../platform/storage.dart';
import '../../../shared/time/day.dart';
import '../../today/presentation/today_view_model.dart';
import 'github.dart';
import 'github_auth.dart';
import 'repository_catalog.dart';
import '../../settings/scheduled_backups.dart';

const vault = FlutterSecureStorage();
const credentialsKey = 'github.credentials';
String trackingKey(String login) => 'github.tracking.${login.toLowerCase()}';
Future<Tracking?> trackingFor(String login) async {
  final raw = await vault.read(key: trackingKey(login));
  return raw == null ? null : Tracking.decode(raw);
}

Future<String?>? _refreshing;
Future<String?> accountToken() =>
    _refreshing ??= _accountToken().whenComplete(() => _refreshing = null);
Future<String?> _accountToken() async {
  final saved = await vault.read(key: credentialsKey);
  if (saved == null) return vault.read(key: 'github.token');
  final data = jsonDecode(saved);
  if (data['expires'] == null ||
      data['expires'] > DateTime.now().millisecondsSinceEpoch + 300000) {
    return data['access'] as String;
  }
  final id = await vault.read(key: 'github.client');
  if (id == null || data['refresh'] == null) {
    throw const FormatException('Reconnect your GitHub account.');
  }
  final auth = DeviceLogin();
  try {
    final next = await auth.renew(id, data['refresh']);
    if (await vault.read(key: credentialsKey) != saved) return null;
    await vault.write(key: credentialsKey, value: jsonEncode(next));
    return next['access'] as String;
  } finally {
    auth.close();
  }
}

Future<({int synced, int failed})> importRepositories(
  AppDatabase db,
  GitHubClient client,
  List<Repository> repos,
  Tracking settings,
  String login,
  String token, {
  bool missingOnly = false,
  Future<bool> Function()? keepGoing,
}) async {
  const concurrency = 4;
  final existing = {
    for (final p in await db.select(db.projects).get()) (p.repo, p.branch): p,
  };
  final queue = [
    for (final repo in repos.where(settings.accepts))
      if (existing[(repo.name, settings.branches[repo.name] ?? repo.branch)]
              ?.archived !=
          true)
        if (!missingOnly ||
            !existing.containsKey((
              repo.name,
              settings.branches[repo.name] ?? repo.branch,
            )))
          (
            repo: repo,
            branch: settings.branches[repo.name] ?? repo.branch,
            previous:
                existing[(
                  repo.name,
                  settings.branches[repo.name] ?? repo.branch,
                )],
          ),
  ];
  var synced = 0, failed = 0;
  Object? fatal;
  for (var i = 0; i < queue.length && fatal == null; i += concurrency) {
    if (keepGoing != null && !await keepGoing()) break;
    final batch = queue.skip(i).take(concurrency);
    await Future.wait(
      batch.map((item) async {
        if (fatal != null) return;
        try {
          if (item.previous != null) client.seed(item.previous!);
          final project = await client.fetch(
            item.repo.name,
            item.previous == null ? login : item.previous!.author,
            item.branch,
            token,
          );
          if (project.isPrivate && !settings.private) return;
          if (fatal != null) return;
          if (item.previous == null) {
            await db
                .into(db.projects)
                .insert(project, mode: InsertMode.insertOrIgnore);
          } else {
            await storeProject(db, project, previous: item.previous);
          }
          synced++;
        } on FormatException catch (e) {
          if (e.message.contains('rejected the token') ||
              e.message.contains('rate limit')) {
            fatal ??= e;
          } else {
            failed++;
          }
        } on SocketException catch (e) {
          fatal ??= e;
        } catch (_) {
          failed++;
        }
      }),
    );
  }
  if (fatal != null) throw fatal!;
  return (synced: synced, failed: failed);
}

const job = 'epoch.github.sync';
final loginProvider = FutureProvider(
  (ref) => vault.read(key: 'github.login'),
  retry: (_, _) => null,
);
final syncProvider = FutureProvider(
  (ref) async => Platform.isAndroid && await vault.read(key: job) != null,
);
final linksProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.codingLinks).watch();
});

Set<DateTime> activityDays(Project project, [String? login]) {
  final data = jsonDecode(project.commitDays ?? '{}');
  final List days =
      login == null || project.author?.toLowerCase() == login.toLowerCase()
      ? data['days'] ?? []
      : data['contributors']?[login.toLowerCase()] ?? [];
  return days.cast<String>().map(DateTime.parse).toSet();
}

Future<void> applyActivity(
  AppDatabase db,
  Project project,
  DateTime today,
) async {
  final link =
      await (db.select(db.codingLinks)..where(
            (l) =>
                l.repo.equals(project.repo) & l.branch.equals(project.branch),
          ))
          .getSingleOrNull();
  if (link == null) return;
  final habit = await (db.select(
    db.habits,
  )..where((h) => h.id.equals(link.habit))).getSingleOrNull();
  if (habit == null || habit.target != null) return;
  final applied = Set<String>.from(jsonDecode(link.applied));
  final toInsert = <HabitLogsCompanion>[];
  for (final date in activityDays(project, link.login)) {
    if (date.isBefore(link.since.toUtc()) ||
        date.isBefore(habit.firstDay.toUtc()) ||
        date.isAfter(today)) {
      continue;
    }
    if (habit.weeklyGoal == null &&
        habit.weekdays & (1 << (date.weekday - 1)) == 0) {
      continue;
    }
    if (!applied.add(date.toIso8601String())) continue;
    toInsert.add(HabitLogsCompanion.insert(habit: habit.id, day: date));
  }
  if (toInsert.isNotEmpty) {
    await db.batch((b) {
      b.insertAll(db.habitLogs, toInsert, mode: InsertMode.insertOrIgnore);
    });
    await db
        .update(db.codingLinks)
        .replace(link.copyWith(applied: jsonEncode(applied.toList())));
  }
}

Future<void> setProjectArchived(
  AppDatabase db,
  Project p,
  bool archived,
) async {
  await (db.update(db.projects)
        ..where((r) => r.repo.equals(p.repo) & r.branch.equals(p.branch)))
      .write(ProjectsCompanion(archived: Value(archived)));
}

Future<void> storeProject(
  AppDatabase db,
  Project project, {
  Project? previous,
}) => db.transaction(() async {
  if (previous == null) {
    final old =
        await (db.select(db.projects)..where(
              (p) =>
                  p.repo.equals(project.repo) & p.branch.equals(project.branch),
            ))
            .getSingleOrNull();
    if (old?.author != project.author) {
      await (db.delete(db.codingLinks)..where(
            (l) =>
                l.repo.equals(project.repo) & l.branch.equals(project.branch),
          ))
          .go();
    }
    await db.into(db.projects).insertOnConflictUpdate(project);
  } else {
    final changed =
        await (db.update(db.projects)..where(
              (p) =>
                  p.repo.equals(previous.repo) &
                  p.branch.equals(previous.branch) &
                  (p.archived.isNull() | p.archived.equals(false)) &
                  p.refreshed.equals(previous.refreshed) &
                  p.author.equalsNullable(previous.author),
            ))
            .write(project);
    if (changed == 0) return;
  }
  await applyActivity(db, project, calendarDay(DateTime.now()));
});

Future<void> setSync(bool enable) async {
  if (!enable) {
    await vault.delete(key: job);
    await Workmanager().cancelByUniqueName(job);
    return;
  }
  final file = await databaseFile();
  await Workmanager().initialize(githubWorker);
  await vault.write(key: job, value: file.path);
  try {
    await Workmanager().registerPeriodicTask(
      job,
      job,
      frequency: const Duration(hours: 1),
      constraints: Constraints(networkType: NetworkType.connected),
    );
  } catch (_) {
    await vault.delete(key: job);
    rethrow;
  }
}

@pragma('vm:entry-point')
void githubWorker() {
  Workmanager().executeTask((task, _) async {
    if (task == backupJob) return runScheduledBackup(background: true);
    if (task != job) return true;
    final path = await vault.read(key: job);
    if (path == null || !await File(path).exists()) return true;
    final db = AppDatabase(NativeDatabase(File(path)));
    final client = GitHubClient();
    try {
      final token = await accountToken();
      final login = await vault.read(key: 'github.login');
      final settings = login == null ? null : await trackingFor(login);
      var failed = false;
      final saved = await db.select(db.projects).get();
      if (settings != null && login != null && token != null) {
        final catalog = RepositoryCatalog(token);
        var config = settings.encode();
        try {
          final repos = await catalog.repositories();
          if (await vault.read(key: trackingKey(login)) != config) return true;
          settings.rememberDefaults(repos);
          config = settings.encode();
          await vault.write(key: trackingKey(login), value: config);
          await importRepositories(
            db,
            client,
            repos,
            settings,
            login,
            token,
            missingOnly: true,
            keepGoing: () async =>
                await vault.read(key: job) != null &&
                await vault.read(key: 'github.login') == login &&
                await vault.read(key: trackingKey(login)) == config,
          );
        } catch (_) {
          failed = true;
        } finally {
          catalog.close();
        }
      }
      const concurrency = 4;
      final eligible = [
        for (final p in saved)
          if (p.archived != true &&
              (settings == null || settings.enabled(p.repo)) &&
              (settings == null || !p.isPrivate || settings.private))
            p,
      ];
      for (var i = 0; i < eligible.length; i += concurrency) {
        if (await vault.read(key: job) == null) break;
        final batch = eligible.skip(i).take(concurrency);
        await Future.wait(
          batch.map((p) async {
            final access = p.isPrivate
                ? await vault.read(key: 'private.${p.repo}') ??
                      (settings?.private == true ? token : null)
                : token;
            if (p.isPrivate && access == null) return;
            try {
              client.seed(p);
              final result = await client.fetch(
                p.repo,
                p.author,
                p.branch,
                access,
              );
              await storeProject(db, result, previous: p);
            } on FormatException {
              // Permission errors must wait for the next scheduled run or a credential change.
              return;
            } catch (_) {
              failed = true;
            }
          }),
        );
      }
      return !failed;
    } on FormatException {
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close();
      await db.close();
    }
  });
}
