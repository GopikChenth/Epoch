import 'dart:async';
import '../../shared/undo.dart';
import 'dart:convert';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import '../../shared/haptics.dart';
import '../../shared/skeleton.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/app_database.dart';
import '../../shared/time/day.dart';
import '../today/presentation/today_view_model.dart';
import '../habits/presentation/habit_card.dart';
import '../habits/domain/habit_history.dart';
import 'gym_progress.dart';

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

String _key(DateTime day) => gymDate(day);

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

class _ExerciseRow extends ConsumerWidget {
  const _ExerciseRow(
    this.progress,
    this.name, {
    required this.future,
    this.onLog,
  });
  final GymProgress progress;
  final String name;
  final bool future;
  final VoidCallback? onLog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checked = progress.checked(name);
    Future<void> toggle() async {
      try {
        await markExercise(
          ref.read(databaseProvider),
          progress.plan,
          name,
          !checked,
        );
        AppHaptics.select();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not update exercise. Try again.'),
            ),
          );
        }
      }
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      minTileHeight: 48,
      horizontalTitleGap: 4,
      leading: Checkbox(
        semanticLabel: name,
        value: checked,
        onChanged: future ? null : (_) => toggle(),
      ),
      title: Text(
        name,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          decoration: checked ? TextDecoration.lineThrough : null,
        ),
      ),
      enabled: !future,
      onTap: future ? null : toggle,
      trailing: onLog == null || future
          ? null
          : IconButton(
              tooltip: 'Log set for $name',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: onLog,
            ),
    );
  }
}

class GymCard extends ConsumerWidget {
  const GymCard({super.key, required this.day, required this.today});
  final DateTime day, today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = ref.watch(_sets(day));
    final progress = ref.watch(gymProgressProvider).value?[day];
    final history = ref.watch(gymHistoryProvider(today));
    final done = history?.completed.contains(day) ?? false;
    void open(DateTime date) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GymScreen(day: date, today: today),
      ),
    );
    final colors = Theme.of(context).colorScheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colors.surfaceContainer,
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: CircleAvatar(
              backgroundColor: done
                  ? colors.primary
                  : colors.secondaryContainer,
              foregroundColor: done
                  ? colors.onPrimary
                  : colors.onSecondaryContainer,
              child: Icon(
                done ? Icons.check_rounded : Icons.fitness_center_rounded,
              ),
            ),
            title: const Text(
              'Gym',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              progress != null
                  ? '${progress.plan.name} · ${progress.summary}'
                  : sets.when(
                      data: (rows) =>
                          rows.isEmpty ? 'Choose a routine' : _summary(rows),
                      loading: () => 'Loading workout…',
                      error: (_, _) => 'Could not load workout',
                    ),
            ),
            textColor: colors.onSurface,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => open(day),
          ),
          if (progress != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: LinearProgressIndicator(
                value: progress.count / progress.exercises.length,
                semanticsLabel: 'Gym routine progress',
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          if (progress != null)
            for (final name in progress.exercises)
              _ExerciseRow(progress, name, future: day.isAfter(today)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: HabitCalendar(
              day: day,
              today: today,
              history:
                  history ??
                  HabitHistory(
                    today,
                    null,
                    {},
                    options: const HabitOptions(weekdays: 0),
                  ),
              onSelect: open,
            ),
          ),
        ],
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

  Future<List<GymSet>?> _loadHistory() async {
    final current = ref.read(_history);
    if (current.hasValue) return current.requireValue;
    try {
      return await ref.read(_history.future);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load workout history.')),
        );
      }
      return null;
    }
  }

  Iterable<String> _savedNames(List<GymSet> history) => {
    for (final row in history) row.exercise,
    for (final routine in ref.read(_routines).value ?? const <GymRoutine>[])
      ..._names(routine),
  };

  Future<void> editRoutine([GymRoutine? routine]) async {
    final history = await _loadHistory();
    if (!mounted || history == null) return;
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _RoutineEditor(routine, _savedNames(history)),
    );
    if (!mounted || result == null) return;
    final date = day;
    await write(
      (db) => db.transaction(() async {
        final row = GymRoutinesCompanion.insert(
          name: result.$1,
          exercises: result.$2,
        );
        final id = routine?.id ?? await db.into(db.gymRoutines).insert(row);
        if (routine != null) {
          await (db.update(
            db.gymRoutines,
          )..where((r) => r.id.equals(routine.id))).write(row);
        }
        await assignRoutine(
          db,
          date,
          GymRoutine(id: id, name: result.$1, exercises: result.$2),
        );
      }),
    );
  }

  Future<void> deleteRoutine(GymRoutine routine) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete routine?'),
        content: Text(
          'Remove “${routine.name}” from saved routines? Planned days and logged sets will stay in history.',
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
        if (mounted) {
          offerUndo(context, 'Routine deleted', () async {
            await db.into(db.gymRoutines).insert(routine);
          });
        }
      });
    }
  }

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
    final history = await _loadHistory();
    if (!mounted || history == null) return;
    final date = _key(day);
    final last = <String, GymSet>{};
    for (final row in history) {
      if (row.day.compareTo(date) < 0) {
        last.putIfAbsent(row.exercise.toLowerCase(), () => row);
      }
    }
    final names = _savedNames(history);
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
      await recordGymSet(db, result);
      if (mounted && day == widget.today) ref.read(_rest.notifier).start();
    });
  }

  Future<void> pickDay() async {
    final date = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(1),
      lastDate: DateTime(widget.today.year + 10, 12, 31),
    );
    if (mounted && date != null) setState(() => day = calendarDay(date));
  }

  @override
  Widget build(BuildContext context) {
    // Keep workout history warm for dialogs/history without rebuilding on edits.
    ref.listen(_history, (_, _) {});
    final sets = ref.watch(_sets(day));
    final routines = ref.watch(_routines);
    final plans = ref.watch(gymProgressProvider);
    final progress = plans.value?[day];
    final active = routines.value
        ?.where((r) => r.id == progress?.plan.routineId)
        .firstOrNull;
    final future = day.isAfter(widget.today);
    final theme = Theme.of(context);
    final rows = sets.value ?? const <GymSet>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gym'),
        actions: [
          IconButton(
            tooltip: 'Workout history',
            icon: const Icon(Icons.history),
            onPressed: () async {
              final historyRows = await _loadHistory();
              if (!context.mounted || historyRows == null) return;
              final date = await Navigator.push<DateTime>(
                context,
                MaterialPageRoute(builder: (_) => _History(historyRows)),
              );
              if (mounted && date != null) setState(() => day = date);
            },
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
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                day == widget.today
                                    ? 'Today'
                                    : future
                                    ? 'Plan'
                                    : 'Workout',
                                style: theme.textTheme.headlineMedium,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: pickDay,
                              icon: const Icon(Icons.calendar_month_outlined),
                              label: Text(
                                MaterialLocalizations.of(
                                  context,
                                ).formatMediumDate(day),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          progress == null
                              ? 'Choose a routine for this day to track Gym as a habit.'
                              : 'Log one set of each exercise to complete Gym for this day.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final routine
                                in routines.value ?? const <GymRoutine>[])
                              ChoiceChip(
                                label: Text(routine.name),
                                selected: active?.id == routine.id,
                                onSelected: (value) => write(
                                  (db) => assignRoutine(
                                    db,
                                    day,
                                    value ? routine : null,
                                  ),
                                ),
                              ),
                            ActionChip(
                              avatar: const Icon(Icons.add),
                              label: const Text('New routine'),
                              onPressed: () => editRoutine(),
                            ),
                          ],
                        ),
                        if (routines.hasError)
                          TextButton(
                            onPressed: () => ref.invalidate(_routines),
                            child: const Text('Retry loading routines'),
                          ),
                        if (plans.hasError)
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(gymProgressProvider),
                            child: const Text('Retry loading workout plan'),
                          ),
                        if (progress != null)
                          Card.outlined(
                            child: Column(
                              children: [
                                ListTile(
                                  title: Text(progress.plan.name),
                                  subtitle: Text(
                                    future ? 'Scheduled' : progress.summary,
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (active != null)
                                        IconButton(
                                          tooltip: 'Edit routine',
                                          onPressed: () => editRoutine(active),
                                          icon: const Icon(Icons.edit_outlined),
                                        ),
                                      if (active != null)
                                        IconButton(
                                          tooltip: 'Delete routine',
                                          onPressed: () =>
                                              deleteRoutine(active),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                        ),
                                      if (active == null)
                                        IconButton(
                                          tooltip: 'Remove from this day',
                                          onPressed: () => write(
                                            (db) =>
                                                assignRoutine(db, day, null),
                                          ),
                                          icon: const Icon(Icons.close),
                                        ),
                                    ],
                                  ),
                                ),
                                for (final name in progress.exercises)
                                  _ExerciseRow(
                                    progress,
                                    name,
                                    future: future,
                                    onLog: () => log(exercise: name),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),
                        if (sets.isLoading && !sets.hasValue)
                          const GymSetsSkeleton()
                        else if (sets.hasError && !sets.hasValue)
                          TextButton(
                            onPressed: () => ref.invalidate(_sets(day)),
                            child: const Text('Retry loading sets'),
                          )
                        else if (rows.isEmpty && progress == null)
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
                        else if (rows.isNotEmpty) ...[
                          Text(
                            _summary(rows),
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
                  ),
                ),
                if (sets.hasValue && rows.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        return Card.filled(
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
                                        if (context.mounted) {
                                          offerUndo(
                                            context,
                                            'Set removed',
                                            () async {
                                              await db
                                                  .into(db.gymSets)
                                                  .insert(row);
                                            },
                                          );
                                        }
                                      });
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                if (sets.hasValue && !future)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    sliver: SliverToBoxAdapter(
                      child: FilledButton.icon(
                        onPressed: () => log(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add set'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final _trailingZero = RegExp(r'\.0$');

String _number(double value) =>
    value.toString().replaceFirst(_trailingZero, '');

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
  bool typingWeight = false;
  double initialKg = 0;

  @override
  void initState() {
    super.initState();
    fill(widget.previous ?? last);
  }

  void fill(GymSet? row) {
    initialKg = row?.kg ?? 0;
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
            onChanged: (_) {
              if (changed) return;
              final previousKg = initialKg;
              fill(last);
              if (initialKg != previousKg && !typingWeight) {
                setState(() {});
              }
            },
            validator: (_) => exercise.isEmpty ? 'Enter an exercise' : null,
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: name,
            builder: (_, _, _) {
              if (last case final row?) {
                return Text(
                  "Last workout · ${row.kg == 0 ? 'Bodyweight' : '${_number(row.kg)} kg'} × ${row.reps}",
                );
              }
              return const SizedBox.shrink();
            },
          ),
          if (!typingWeight)
            _WeightWheel(
              key: ValueKey(initialKg),
              initialKg: initialKg,
              onKeyboard: () => setState(() => typingWeight = true),
              onChanged: (kg) {
                changed = true;
                weightField.text = kg == 0 ? '' : _number(kg);
              },
            )
          else
            TextFormField(
              controller: weightField,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Weight (kg)',
                helperText: 'Leave blank for bodyweight',
                suffixIcon: IconButton(
                  tooltip: 'Use weight wheel',
                  icon: const Icon(Icons.swap_vert_rounded),
                  onPressed: () {
                    final kg = weight.isEmpty ? 0.0 : double.tryParse(weight);
                    if (kg == null || !kg.isFinite || kg < 0) {
                      form.currentState!.validate();
                      return;
                    }
                    setState(() {
                      initialKg = kg;
                      typingWeight = false;
                    });
                  },
                ),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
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

class _WeightWheel extends StatefulWidget {
  const _WeightWheel({
    super.key,
    required this.initialKg,
    required this.onChanged,
    required this.onKeyboard,
  });
  final double initialKg;
  final ValueChanged<double> onChanged;
  final VoidCallback onKeyboard;

  @override
  State<_WeightWheel> createState() => _WeightWheelState();
}

class _WeightWheelState extends State<_WeightWheel> {
  // Keep an exact typed or historical weight between the half-kilo steps.
  late final int start = (widget.initialKg * 2).ceil();
  late final bool extra = start / 2 != widget.initialKg;
  late final controller = FixedExtentScrollController(initialItem: start);
  final tick = Stopwatch();

  double kgAt(int index) {
    if (index == start) return widget.initialKg;
    return (extra && index > start ? index - 1 : index) / 2;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Weight (kg)', style: theme.textTheme.labelLarge),
            ),
            IconButton(
              tooltip: 'Type weight',
              onPressed: widget.onKeyboard,
              icon: const Icon(Icons.keyboard_outlined),
            ),
          ],
        ),
        SizedBox(
          height: 120,
          child: Semantics(
            label: 'Weight in kilograms',
            child: CupertinoPicker.builder(
              scrollController: controller,
              itemExtent: 40,
              diameterRatio: 2.8,
              onSelectedItemChanged: (index) {
                if (!tick.isRunning || tick.elapsedMilliseconds >= 45) {
                  AppHaptics.select();
                  tick
                    ..reset()
                    ..start();
                }
                widget.onChanged(kgAt(index));
              },
              itemBuilder: (context, index) {
                final kg = kgAt(index);
                return Center(
                  child: FittedBox(
                    child: Text(
                      kg == 0 ? 'Bodyweight' : '${_number(kg)} kg',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
