part of 'gym_screen.dart';

class _History extends StatefulWidget {
  const _History(this.rows);
  final List<GymSet> rows;
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  late final days = <String, List<GymSet>>{};
  final exercises = <String, String>{};
  late String selected;
  bool reps = false;

  @override
  void initState() {
    super.initState();
    for (final row in widget.rows) {
      (days[row.day] ??= []).add(row);
      exercises.putIfAbsent(row.exercise.toLowerCase(), () => row.exercise);
    }
    if (exercises.isNotEmpty) selected = exercises.keys.first;
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final points = <String, double>{};
    if (exercises.isNotEmpty) {
      for (final row in widget.rows) {
        if (row.exercise.toLowerCase() != selected) continue;
        final value = reps ? row.reps.toDouble() : row.kg;
        if (value > (points[row.day] ?? -1)) points[row.day] = value;
      }
    }
    final peak = points.values.fold<double>(0, (a, b) => a > b ? a : b);
    final bodyOnly = !reps && peak == 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Workout history')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (days.isEmpty)
                  const Text('Save your first set to see your progress here.')
                else ...[
                  Text('Progress', style: theme.textTheme.headlineSmall),
                  DropdownButton<String>(
                    isExpanded: true,
                    value: selected,
                    items: [
                      for (final e in exercises.entries)
                        DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (value) => setState(() => selected = value!),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Top weight'),
                        selected: !reps,
                        onSelected: (_) => setState(() => reps = false),
                      ),
                      ChoiceChip(
                        label: const Text('Best reps'),
                        selected: reps,
                        onSelected: (_) => setState(() => reps = true),
                      ),
                    ],
                  ),
                  if (bodyOnly)
                    const Text(
                      'Bodyweight exercise. Choose Best reps to compare sessions.',
                    )
                  else
                    for (final point
                        in points.entries.take(7).toList().reversed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 92,
                              child: Text(
                                dates.formatShortDate(
                                  DateTime.parse(point.key),
                                ),
                              ),
                            ),
                            Expanded(
                              child: LinearProgressIndicator(
                                value: point.value / peak,
                                minHeight: 10,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              "${_number(point.value)} ${reps ? 'reps' : 'kg'}",
                            ),
                          ],
                        ),
                      ),
                  const SizedBox(height: 24),
                  Text('Workouts', style: theme.textTheme.headlineSmall),
                  for (final entry in days.entries)
                    ListTile(
                      title: Text(
                        dates.formatFullDate(DateTime.parse(entry.key)),
                      ),
                      subtitle: Text(_summary(entry.value)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pop(
                        context,
                        calendarDay(DateTime.parse(entry.key)),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
