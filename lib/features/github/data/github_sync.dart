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
  final existing = {
    for (final p in await db.select(db.projects).get()) (p.repo, p.branch): p,
  };
  var synced = 0, failed = 0;
  for (final repo in repos.where(settings.accepts)) {
    final branch = settings.branches[repo.name] ?? repo.branch;
    final previous = existing[(repo.name, branch)];
    if (missingOnly && previous != null) continue;
    if (keepGoing != null && !await keepGoing()) break;
    try {
      if (previous != null) client.seed(previous);
      final project = await client.fetch(
        repo.name,
        previous == null ? login : previous.author,
        branch,
        token,
      );
      if (project.isPrivate && !settings.private) continue;
      if (keepGoing != null && !await keepGoing()) break;
      if (previous == null) {
        await db
            .into(db.projects)
            .insert(project, mode: InsertMode.insertOrIgnore);
      } else {
        await storeProject(db, project, previous: previous);
      }
      synced++;
    } on FormatException catch (e) {
      if (e.message.contains('rejected the token') ||
          e.message.contains('rate limit')) {
        rethrow;
      }
      failed++;
    } on SocketException {
      rethrow;
    } catch (_) {
      failed++;
    }
  }
  return (synced: synced, failed: failed);
}

const job = 'epoch.github.sync';
final loginProvider = FutureProvider((ref) => vault.read(key: 'github.login'));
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
  final old = applied.length;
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
    await db
        .into(db.habitLogs)
        .insert(
          HabitLogsCompanion.insert(habit: habit.id, day: date),
          mode: InsertMode.insertOrIgnore,
        );
  }
  if (old != applied.length) {
    await db
        .update(db.codingLinks)
        .replace(link.copyWith(applied: jsonEncode(applied.toList())));
  }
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
      for (final p in saved) {
        if (await vault.read(key: job) == null) break;
        if (settings != null && !settings.enabled(p.repo)) continue;
        if (settings != null && p.isPrivate && !settings.private) continue;
        final access = p.isPrivate
            ? await vault.read(key: 'private.${p.repo}') ??
                  (settings?.private == true ? token : null)
            : token;
        if (p.isPrivate && access == null) continue;
        try {
          client.seed(p);
          final result = await client.fetch(p.repo, p.author, p.branch, access);
          await storeProject(db, result, previous: p);
        } on FormatException {
          // Permission errors must wait for the next scheduled run or a credential change.
          continue;
        } catch (_) {
          failed = true;
        }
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
