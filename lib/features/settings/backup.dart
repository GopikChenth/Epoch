import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import '../../data/database/app_database.dart';
import '../../platform/reminders.dart';
import '../github/data/github.dart';
import '../habits/domain/habit_history.dart';
import '../../shared/haptics.dart';
import 'preferences.dart';

final _backupCodec = json.fuse(utf8);

class EpochBackup {
  final List<Habit> habits;
  final List<Task> tasks;
  final List<HabitLog> logs;
  final List<Project> projects;
  final List<CodingLink> links;
  final List<GymSet>? sets;
  final List<GymRoutine>? routines;
  final List<GymPlan>? plans;
  final Appearance mode;
  final int accent;
  final bool dynamicColors;
  final HapticLevel feedback;

  EpochBackup._(
    this.habits,
    this.tasks,
    this.logs,
    this.projects,
    this.links,
    this.sets,
    this.routines,
    this.plans,
    this.mode,
    this.accent,
    this.dynamicColors,
    this.feedback,
  );

  static Future<EpochBackup> capture(AppDatabase db) => db.transaction(
    () async => EpochBackup._(
      await db.select(db.habits).get(),
      await db.select(db.tasks).get(),
      await db.select(db.habitLogs).get(),
      await db.select(db.projects).get(),
      await db.select(db.codingLinks).get(),
      await db.select(db.gymSets).get(),
      await db.select(db.gymRoutines).get(),
      await db.select(db.gymPlans).get(),
      preferences.mode,
      preferences.accent,
      preferences.dynamicColors,
      AppHaptics.level,
    ),
  );

  Uint8List encode() {
    final encoded = _backupCodec.encode({
      'format': 'epoch',
      'version': 1,
      'created': DateTime.now().toUtc().toIso8601String(),
      'habits': habits,
      'tasks': tasks,
      'logs': logs,
      'projects': projects,
      'links': links,
      if (sets != null) 'gymSets': sets,
      if (routines != null) 'gymRoutines': routines,
      if (plans != null) 'gymPlans': plans,
      'mode': mode.name,
      'accent': accent,
      'dynamic': dynamicColors,
      'haptics': feedback.name,
    });
    return encoded is Uint8List ? encoded : Uint8List.fromList(encoded);
  }

  Future<Uint8List> encodeAsync() => Isolate.run(encode);

  static Future<EpochBackup> decodeAsync(Uint8List bytes) =>
      Isolate.run(() => EpochBackup.decode(bytes));

  factory EpochBackup.decode(Uint8List bytes) {
    try {
      final data = _backupCodec.decode(bytes) as Map<String, dynamic>;
      if (data['format'] != 'epoch' || ![1, 2].contains(data['version'])) {
        throw const FormatException();
      }
      List<T> rows<T>(String key, T Function(Map<String, dynamic>) parse) =>
          (data[key] as List).cast<Map<String, dynamic>>().map(parse).toList();
      final backup = EpochBackup._(
        rows('habits', Habit.fromJson),
        rows('tasks', Task.fromJson),
        rows('logs', HabitLog.fromJson),
        rows('projects', Project.fromJson),
        rows('links', CodingLink.fromJson),
        data.containsKey('gymSets') ? rows('gymSets', GymSet.fromJson) : null,
        data.containsKey('gymRoutines')
            ? rows('gymRoutines', GymRoutine.fromJson)
            : null,
        data.containsKey('gymPlans')
            ? rows('gymPlans', GymPlan.fromJson)
            : null,
        Appearance.values.byName(data['mode']),
        data['accent'],
        data['dynamic'],
        HapticLevel.values.byName(data['haptics']),
      );
      backup.validate();
      return backup;
    } catch (_) {
      throw const FormatException('Invalid or unsupported Epoch backup.');
    }
  }

  void validate() {
    void require(bool value) {
      if (!value) throw const FormatException();
    }

    void time(int? n) => require(n == null || n >= 0 && n < 1440);
    void day(DateTime d) => require(
      d.toUtc().year >= 1 &&
          d.toUtc().year <= 9999 &&
          d.millisecondsSinceEpoch % 86400000 == 0,
    );
    void dates(dynamic list) {
      for (final d in list as List) {
        day(DateTime.parse(d));
      }
    }

    final ids = <int>{},
        taskIds = <int>{},
        branches = <(String, String)>{},
        linked = <(String, String)>{},
        logged = <(int, DateTime)>{};
    require(accent >= 0xff000000 && accent <= 0xffffffff);
    final setIds = <int>{};
    final routineIds = <int>{};
    for (final r in routines ?? const <GymRoutine>[]) {
      final names = (jsonDecode(r.exercises) as List).cast<String>();
      require(
        r.id > 0 &&
            routineIds.add(r.id) &&
            r.name.trim().isNotEmpty &&
            names.isNotEmpty &&
            names.every((name) => name.trim().isNotEmpty) &&
            names.map((name) => name.trim().toLowerCase()).toSet().length ==
                names.length,
      );
    }
    final plannedDays = <String>{};
    for (final p in plans ?? const <GymPlan>[]) {
      final names = (jsonDecode(p.exercises) as List).cast<String>();
      final marks = Map<String, bool>.from(jsonDecode(p.exerciseMarks ?? '{}'));
      require(
        names
            .map((n) => n.trim().toLowerCase())
            .toSet()
            .containsAll(marks.keys),
      );
      require(
        p.routineId > 0 &&
            p.name.trim().isNotEmpty &&
            plannedDays.add(p.day) &&
            DateTime.parse(p.day).toIso8601String().split('T').first == p.day &&
            names.isNotEmpty &&
            names.every((s) => s.trim().isNotEmpty) &&
            names.map((s) => s.trim().toLowerCase()).toSet().length ==
                names.length,
      );
    }
    for (final s in sets ?? const <GymSet>[]) {
      require(
        s.id > 0 &&
            setIds.add(s.id) &&
            s.exercise.trim().isNotEmpty &&
            s.kg.isFinite &&
            s.kg >= 0 &&
            s.reps > 0 &&
            DateTime.parse(s.day).toIso8601String().split('T').first == s.day,
      );
    }
    for (final h in habits) {
      require(
        h.id > 0 &&
            h.id <= 2147483647 &&
            ids.add(h.id) &&
            h.title.trim().isNotEmpty &&
            h.weekdays >= 1 &&
            h.weekdays <= 127,
      );
      day(h.firstDay);
      time(h.timeMinutes);
      require(!h.reminder || h.timeMinutes != null);
      require((h.weeklyGoal ?? 1) >= 1 && (h.weeklyGoal ?? 1) <= 7);
      require(h.target == null || h.target!.isFinite && h.target! > 0);
    }
    for (final t in tasks) {
      require(
        t.id > 0 &&
            t.id <= 2147483647 &&
            taskIds.add(t.id) &&
            t.title.trim().isNotEmpty,
      );
      day(t.day);
      time(t.reminderMinutes);
    }
    for (final l in logs) {
      day(l.day);
      require(ids.contains(l.habit) && logged.add((l.habit, l.day)));
      if (l.recovery != null) Recovery.values.byName(l.recovery!);
      require(l.amount == null || l.amount!.isFinite && l.amount! >= 0);
    }
    for (final p in projects) {
      require(
        repositoryName(p.repo) == p.repo &&
            p.branch.isNotEmpty &&
            branches.add((p.repo, p.branch)),
      );
      if (p.commitDays == null) continue;
      final data = jsonDecode(p.commitDays!);
      dates(data['days']);
      for (final list in (data['contributors'] as Map? ?? {}).values) {
        dates(list);
      }
      for (final c in data['recent'] as List? ?? []) {
        require(
          c['sha'] is String && c['sha'].length >= 7 && c['message'] is String,
        );
        DateTime.parse(c['date']);
      }
    }
    for (final link in links) {
      final key = (link.repo, link.branch);
      require(
        ids.contains(link.habit) && branches.contains(key) && linked.add(key),
      );
      day(link.since);
      dates(jsonDecode(link.applied));
    }
  }

  Future<void> replaceData(AppDatabase db) async {
    validate();
    await db.transaction(() async {
      if (sets != null) await db.delete(db.gymSets).go();
      if (sets != null || plans != null) await db.delete(db.gymPlans).go();
      if (routines != null) await db.delete(db.gymRoutines).go();
      await db.delete(db.codingLinks).go();
      await db.delete(db.habitLogs).go();
      await db.delete(db.projects).go();
      await db.delete(db.tasks).go();
      await db.delete(db.habits).go();
      await db.batch((b) {
        b.insertAll(db.habits, habits);
        if (sets != null) b.insertAll(db.gymSets, sets!);
        if (plans != null) b.insertAll(db.gymPlans, plans!);
        if (routines != null) b.insertAll(db.gymRoutines, routines!);
        b.insertAll(db.tasks, tasks);
        b.insertAll(db.projects, projects);
        b.insertAll(db.habitLogs, logs);
        b.insertAll(db.codingLinks, links);
      });
    });
  }

  Future<void> applyDeviceSettings() async {
    await preferences.customize(
      appearance: mode,
      color: accent,
      dynamicMode: dynamicColors,
      feedback: feedback,
    );
    if (!Reminders.supported) return;
    await Reminders.clearAll();
    for (final h in habits.where((h) => h.reminder)) {
      await Reminders.update(h.id, h);
    }
    for (final t in tasks.where((t) => !t.done && t.reminderMinutes != null)) {
      await Reminders.task(t.id, t);
    }
  }
}
