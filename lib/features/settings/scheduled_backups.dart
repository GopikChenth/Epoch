import 'dart:async';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../../data/database/app_database.dart';
import '../../platform/storage.dart';
import 'backup.dart';
import 'preferences.dart';

export 'preferences.dart' show backupJob;

final _settings = SharedPreferencesAsync();

Future<String?> backupPath() async => _settings.getString(backupJob);

Future<List<File>> savedBackups(Directory folder) async {
  if (!await folder.exists()) return [];
  final files = await folder
      .list(followLinks: false)
      .where(
        (e) =>
            e is File &&
            RegExp(
              r'^epoch-\d{4}-\d\d-\d\d\.json$',
            ).hasMatch(e.uri.pathSegments.last),
      )
      .cast<File>()
      .toList();
  files.sort((a, b) => b.path.compareTo(a.path));
  return files;
}

Future<Directory> backupFolder() async =>
    Directory('${(await databaseFile()).parent.path}/backups');

Future<void> saveDaily(AppDatabase db, Directory folder, DateTime now) async {
  final date = now.toIso8601String().substring(0, 10);
  final target = File('${folder.path}/epoch-$date.json');
  if (await target.exists()) return;
  await folder.create(recursive: true);
  final backup = await EpochBackup.capture(db);
  final bytes = await backup.encodeAsync();
  if (bytes.length > 32 * 1024 * 1024) {
    throw const FormatException('Backup exceeds 32 MB.');
  }
  final temp = File(
    '${target.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
  );
  try {
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(target.path);
  } finally {
    if (await temp.exists()) await temp.delete();
  }
  for (final old in (await savedBackups(folder)).skip(7)) {
    await old.delete();
  }
}

Future<bool> runScheduledBackup({bool background = false}) async {
  try {
    final path = await backupPath();
    if (path == null || !await File(path).exists()) return true;
    if (background) await preferences.load(background: true);
    final db = AppDatabase(NativeDatabase(File(path)));
    try {
      await saveDaily(
        db,
        Directory('${File(path).parent.path}/backups'),
        DateTime.now(),
      );
    } finally {
      await db.close();
    }
    return true;
  } catch (_) {
    return false;
  }
}

void startDesktopBackups() {
  if (!Platform.isWindows) return;
  unawaited(runScheduledBackup());
  Timer.periodic(const Duration(minutes: 30), (_) => runScheduledBackup());
}

Future<void> configureBackups(
  bool enabled,
  AppDatabase db,
  void Function() dispatcher,
) async {
  if (!enabled) {
    await _settings.remove(backupJob);
    preferences.dailyBackups = false;
    if (Platform.isAndroid) await Workmanager().cancelByUniqueName(backupJob);
    return;
  }
  await saveDaily(db, await backupFolder(), DateTime.now());
  await _settings.setString(backupJob, (await databaseFile()).path);
  try {
    if (Platform.isAndroid) {
      await Workmanager().initialize(dispatcher);
      await Workmanager().registerPeriodicTask(
        backupJob,
        backupJob,
        frequency: const Duration(days: 1),
      );
    }
    preferences.dailyBackups = true;
  } catch (_) {
    await _settings.remove(backupJob);
    rethrow;
  }
}
