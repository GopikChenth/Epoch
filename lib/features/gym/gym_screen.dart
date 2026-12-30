import 'dart:async';
import 'dart:convert';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/app_database.dart';
import '../../shared/time/day.dart';
import '../today/presentation/today_view_model.dart';

part 'routines.dart';
part 'rest_timer.dart';
part 'history.dart';

final _history = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.gymSets)..orderBy([
        (s) => OrderingTerm.desc(s.day),
        (s) => OrderingTerm.desc(s.id),
      ]))
      .watch();
});

String _key(DateTime day) => day.toIso8601String().split('T').first;

final _sets = StreamProvider.autoDispose.family<List<GymSet>, DateTime>((
  ref,
  day,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.gymSets)
        ..where((s) => s.day.equals(_key(day)))
        ..orderBy([(s) => OrderingTerm.asc(s.id)]))
      .watch();
});

String _summary(List<GymSet> sets) {
  if (sets.isEmpty) return 'Log a workout';
  final count = sets.map((s) => s.exercise.toLowerCase()).toSet().length;
  return "$count exercise${count == 1 ? '' : 's'} · ${sets.length} set${sets.length == 1 ? '' : 's'}";
}

class GymCard extends ConsumerWidget {
  const GymCard({super.key, required this.day, required this.today});
  final DateTime day, today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = ref.watch(_sets(day));
    final colors = Theme.of(context).colorScheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colors.secondaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: colors.onSecondaryContainer,
          foregroundColor: colors.secondaryContainer,
          child: const Icon(Icons.fitness_center_rounded),
        ),
        title: const Text('Gym', style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          sets.when(
            data: (rows) =>
                day.isAfter(today) ? 'View workout history' : _summary(rows),
            loading: () => 'Loading workout…',
            error: (_, _) => 'Could not load workout',
          ),
        ),
        textColor: colors.onSecondaryContainer,
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                GymScreen(day: day.isAfter(today) ? today : day, today: today),
          ),
        ),
      ),
    );
  }
}

class GymScreen extends ConsumerStatefulWidget {
  const GymScreen({super.key, required this.day, required this.today});
  final DateTime day, today;

  @override
  ConsumerState<GymScreen> createState() => _GymScreenState();
}

class _GymScreenState extends ConsumerState<GymScreen> {
  late DateTime day = widget.day;
  int? selected;

  Future<void> editRoutine([GymRoutine? routine]) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _RoutineEditor(routine, savedNames),
    );
    if (!mounted || result == null) return;
    await write((db) async {
      final row = GymRoutinesCompanion.insert(
        name: result.$1,
        exercises: result.$2,
      );
      if (routine == null) {
        final id = await db.into(db.gymRoutines).insert(row);
        if (mounted) setState(() => selected = id);
      } else {
        await (db.update(
          db.gymRoutines,
        )..where((r) => r.id.equals(routine.id))).write(row);
      }
    });
  }

  Future<void> deleteRoutine(GymRoutine routine) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete routine?'),
        content: Text(
          'Remove “${routine.name}”? Your logged sets will stay in history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (mounted && ok == true) {
      await write((db) async {
        await db.delete(db.gymRoutines).delete(routine);
        if (mounted) setState(() => selected = null);
      });
    }
  }

  Iterable<String> get savedNames => {
    for (final row in ref.read(_history).value ?? const <GymSet>[])
      row.exercise,
    for (final routine in ref.read(_routines).value ?? const <GymRoutine>[])
      ..._names(routine),
  };

  Future<void> write(Future<void> Function(AppDatabase) action) async {
    try {
      await action(ref.read(databaseProvider));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save workout changes.')),
        );
      }
    }
  }

  Future<void> log({GymSet? previous, String? exercise}) async {
    final date = _key(day);
    final last = <String, GymSet>{};
    for (final row in ref.read(_history).value ?? const <GymSet>[]) {
      if (row.day.compareTo(date) < 0) {
        last.putIfAbsent(row.exercise.toLowerCase(), () => row);
      }
    }
    final names = savedNames;
    final result = await showDialog<GymSetsCompanion>(
      context: context,
      builder: (_) => _SetDialog(
        day: date,
        previous: previous,
        exercise: exercise,
        last: last,
        names: names,
      ),
    );
    if (result == null || !mounted) return;
    await write((db) async {
      await db.into(db.gymSets).insert(result);
      if (mounted && day == widget.today) ref.read(_rest.notifier).start();
    });
  }

  Future<void> pickDay() async {
    final date = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(1),
      lastDate: widget.today,
    );
    if (mounted && date != null) setState(() => day = calendarDay(date));
  }

  @override
  Widget build(BuildContext context) {
    final sets = ref.watch(_sets(day));
    final history = ref.watch(_history);
    final routines = ref.watch(_routines);
    final active = routines.value?.where((r) => r.id == selected).firstOrNull;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gym'),
        actions: [
          IconButton(
            tooltip: 'Workout history',
            icon: const Icon(Icons.history),
            onPressed: history.hasValue
                ? () async {
                    final date = await Navigator.push<DateTime>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _History(history.requireValue),
                      ),
                    );
                    if (mounted && date != null) setState(() => day = date);
                  }
                : null,
          ),
        ],
      ),
      bottomNavigationBar: day == widget.today
          ? const SafeArea(top: false, child: _RestBar())
          : null,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        day == widget.today ? 'Today' : 'Workout',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: pickDay,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(
                        MaterialLocalizations.of(context).formatMediumDate(day),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final routine
                        in routines.value ?? const <GymRoutine>[])
                      ChoiceChip(
                        label: Text(routine.name),
                        selected: selected == routine.id,
                        onSelected: (value) => setState(
                          () => selected = value ? routine.id : null,
                        ),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add),
                      label: const Text('New routine'),
                      onPressed: () => editRoutine(),
                    ),
                  ],
                ),
                if (routines.hasError || history.hasError)
                  TextButton(
                    onPressed: () {
                      ref.invalidate(_routines);
                      ref.invalidate(_history);
                    },
                    child: const Text('Retry loading routines and history'),
                  ),
                if (active != null)
                  Card.outlined(
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(active.name),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit routine',
                                onPressed: () => editRoutine(active),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Delete routine',
                                onPressed: () => deleteRoutine(active),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                        for (final name in _names(active))
                          ListTile(
                            title: Text(name),
                            trailing: const Icon(Icons.add_circle_outline),
                            onTap: () => log(exercise: name),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                ...sets.when<List<Widget>>(
                  loading: () => [const LinearProgressIndicator()],
                  error: (_, _) => [
                    TextButton(
                      onPressed: () => ref.invalidate(_sets(day)),
                      child: const Text('Retry loading sets'),
                    ),
                  ],
                  data: (rows) => [
                    if (rows.isEmpty && active == null)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          spacing: 12,
                          children: [
                            Icon(Icons.fitness_center_rounded, size: 48),
                            Text('No sets logged for this day'),
                          ],
                        ),
                      )
                    else ...[
                      Text(_summary(rows), style: theme.textTheme.titleMedium),
                      const SizedBox(height: 12),
                      for (final row in rows)
                        Card.filled(
                          child: ListTile(
                            title: Text(row.exercise),
                            subtitle: Text(
                              "${row.kg == 0 ? 'Bodyweight' : '${_number(row.kg)} kg'} × ${row.reps}",
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Repeat set',
                                  icon: const Icon(Icons.content_copy_rounded),
                                  onPressed: () => log(previous: row),
                                ),
                                IconButton(
                                  tooltip: 'Remove set',
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () async {
                                    final remove = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('Remove set?'),
                                        content: Text(row.exercise),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: const Text('Remove'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (mounted && remove == true) {
                                      await write((db) async {
                                        await db.delete(db.gymSets).delete(row);
                                      });
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => log(),
                      icon: const Icon(Icons.add),
                      label: const Text('Add set'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _number(double value) =>
    value.toString().replaceFirst(RegExp(r'\.0$'), '');

class _SetDialog extends StatefulWidget {
  const _SetDialog({
    required this.day,
    this.previous,
    this.exercise,
    required this.last,
    required this.names,
  });
  final String day;
  final String? exercise;
  final Map<String, GymSet> last;
  final Iterable<String> names;
  final GymSet? previous;
  @override
  State<_SetDialog> createState() => _SetDialogState();
}

class _SetDialogState extends State<_SetDialog> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text: widget.previous?.exercise ?? widget.exercise,
  );
  final weightField = TextEditingController();
  final repsField = TextEditingController();
  String get exercise => name.text.trim();
  String get weight => weightField.text.trim().replaceAll(',', '.');
  String get reps => repsField.text.trim();
  GymSet? get last => widget.last[exercise.toLowerCase()];
  bool changed = false;

  @override
  void initState() {
    super.initState();
    fill(widget.previous ?? last);
  }

  void fill(GymSet? row) {
    weightField.text = row == null || row.kg == 0 ? '' : _number(row.kg);
    repsField.text = row?.reps.toString() ?? '';
  }

  @override
  void dispose() {
    name.dispose();
    weightField.dispose();
    repsField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.previous == null ? 'Add set' : 'Repeat set'),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          TextFormField(
            controller: name,
            autofocus: widget.previous == null && widget.exercise == null,
            decoration: InputDecoration(
              labelText: 'Exercise',
              suffixIcon: IconButton(
                tooltip: 'Exercise library',
                icon: const Icon(Icons.list_alt),
                onPressed: () async {
                  final picked = await _chooseExercise(context, widget.names);
                  if (!mounted || picked == null) return;
                  setState(() {
                    name.text = picked;
                    if (!changed) fill(last);
                  });
                },
              ),
            ),
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {
              if (!changed) fill(last);
            }),
            validator: (_) => exercise.isEmpty ? 'Enter an exercise' : null,
          ),
          if (last case final row?)
            Text(
              "Last workout · ${row.kg == 0 ? 'Bodyweight' : '${_number(row.kg)} kg'} × ${row.reps}",
            ),
          TextFormField(
            controller: weightField,
            decoration: const InputDecoration(
              labelText: 'Weight (kg)',
              helperText: 'Leave blank for bodyweight',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => changed = true,
            validator: (_) {
              final kg = double.tryParse(weight);
              return weight.isEmpty || (kg != null && kg.isFinite && kg >= 0)
                  ? null
                  : 'Enter a valid weight';
            },
          ),
          TextFormField(
            controller: repsField,
            decoration: const InputDecoration(labelText: 'Reps'),
            keyboardType: TextInputType.number,
            onChanged: (_) => changed = true,
            validator: (_) => (int.tryParse(reps, radix: 10) ?? 0) > 0
                ? null
                : 'Enter at least one rep',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!form.currentState!.validate()) return;
          Navigator.pop(
            context,
            GymSetsCompanion.insert(
              day: widget.day,
              exercise: exercise,
              kg: double.tryParse(weight) ?? 0,
              reps: int.parse(reps),
            ),
          );
        },
        child: const Text('Save set'),
      ),
    ],
  );
}
