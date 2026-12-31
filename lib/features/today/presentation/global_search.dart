import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/database/app_database.dart';
import '../../../shared/time/day.dart';
import '../../github/presentation/github_screen.dart';
import '../../gym/gym_screen.dart';
import '../domain/plan.dart';
import 'item_editor.dart';
import 'today_view_model.dart';

class GlobalSearchButton extends ConsumerWidget {
  const GlobalSearchButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: 'Search Epoch',
    icon: const Icon(Icons.search_rounded),
    onPressed: () => openSearch(context, ref),
  );
}

Future<void> openSearch(BuildContext context, WidgetRef ref) async {
  final search = _Search(ref.read(databaseProvider));
  final item = await showSearch<Object?>(context: context, delegate: search);
  if (!context.mounted || item == null) return;
  final today = calendarDay(DateTime.now());
  if (item is Project) {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProjectDetail(item, today)),
    );
    return;
  }
  if (item is GymSet || item is GymRoutine || item is GymPlan) {
    final date = switch (item) {
      GymSet s => DateTime.parse(s.day),
      GymPlan p => DateTime.parse(p.day),
      _ => today,
    };
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GymScreen(
          day: DateTime.utc(date.year, date.month, date.day),
          today: today,
        ),
      ),
    );
    return;
  }
  final planner = ref.read(plannerProvider);
  final kind = item is Task ? Kind.task : Kind.habit;
  var day = today;
  final int id;
  if (item is Task) {
    day = item.day.toUtc();
    id = item.id;
  } else {
    final habit = item as Habit;
    id = habit.id;
    if (day.isBefore(habit.firstDay.toUtc())) day = habit.firstDay.toUtc();
    for (
      var i = 0;
      i < 7 &&
          habit.weeklyGoal == null &&
          habit.weekdays & (1 << (day.weekday - 1)) == 0;
      i++
    ) {
      day = day.add(const Duration(days: 1));
    }
  }
  final items =
      await (kind == Kind.task
              ? planner.watchTasks(day)
              : planner.watchHabitsForDay(day))
          .first;
  final found = items.where((i) => i.id == id).firstOrNull;
  if (context.mounted && found != null) {
    await openItemEditor(
      context,
      planner: planner,
      kind: kind,
      day: day,
      item: found,
    );
  }
}

typedef _Hit = ({Object row, IconData icon, String title, String subtitle});

class _Search extends SearchDelegate<Object?> {
  _Search(AppDatabase db)
    : entries = _load(db),
      super(searchFieldLabel: 'Search Epoch');
  final Future<List<_Hit>> entries;
  static Future<List<_Hit>> _load(AppDatabase db) async => [
    for (final h in await db.select(db.habits).get())
      (
        row: h,
        icon: Icons.repeat,
        title: h.title,
        subtitle: h.description.isEmpty ? 'Habit' : 'Habit · ${h.description}',
      ),
    for (final t in await db.select(db.tasks).get())
      (
        row: t,
        icon: t.done ? Icons.check_circle : Icons.checklist,
        title: t.title,
        subtitle: 'Task · ${t.day.toUtc().toIso8601String().substring(0, 10)}',
      ),
    for (final p in await db.select(db.projects).get())
      (
        row: p,
        icon: Icons.code,
        title: p.repo,
        subtitle: '${p.archived == true ? "Archived" : "GitHub"} · ${p.branch}',
      ),
    for (final r in await db.select(db.gymRoutines).get())
      (
        row: r,
        icon: Icons.fitness_center,
        title: r.name,
        subtitle: 'Routine · ${(jsonDecode(r.exercises) as List).join(', ')}',
      ),
    for (final p in await db.select(db.gymPlans).get())
      (
        row: p,
        icon: Icons.event,
        title: p.name,
        subtitle: 'Workout · ${p.day}',
      ),
    for (final s in await db.select(db.gymSets).get())
      (
        row: s,
        icon: Icons.fitness_center,
        title: s.exercise,
        subtitle: '${s.day} · ${s.kg} kg × ${s.reps}',
      ),
  ];
  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        tooltip: 'Clear',
        onPressed: () => query = '',
        icon: const Icon(Icons.clear),
      ),
  ];
  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Search habits, tasks, repositories and workouts.'),
        ),
      );
    }
    return FutureBuilder<List<_Hit>>(
      future: entries,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not read local data.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final hits = snapshot.data!
            .where(
              (h) => '${h.title} ${h.subtitle}'.toLowerCase().contains(term),
            )
            .toList();
        if (hits.isEmpty) return const Center(child: Text('No matches'));
        return ListView.builder(
          itemCount: hits.length,
          itemBuilder: (_, i) {
            final h = hits[i];
            return ListTile(
              leading: Icon(h.icon),
              title: Text(h.title),
              subtitle: Text(
                h.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => close(context, h.row),
            );
          },
        );
      },
    );
  }
}
