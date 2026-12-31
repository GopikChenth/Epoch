part of 'gym_screen.dart';

class _History extends StatefulWidget {
  const _History(this.rows);
  final List<GymSet> rows;
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  final days = <String, List<GymSet>>{};
  late final List<({String key, DateTime date, List<GymSet> sets})> dayEntries;
  final exercises = <String, String>{};
  late String selected;
  bool reps = false;
  List<({DateTime date, double value})> _points = const [];
  double _peak = 0;

  @override
  void initState() {
    super.initState();
    for (final row in widget.rows) {
      (days[row.day] ??= []).add(row);
      exercises.putIfAbsent(row.exercise.toLowerCase(), () => row.exercise);
    }
    dayEntries = [
      for (final entry in days.entries)
        (
          key: entry.key,
          date: DateTime.parse(entry.key),
          sets: entry.value,
        ),
    ];
    if (exercises.isNotEmpty) {
      selected = exercises.keys.first;
      _recomputePoints();
    }
  }

  void _recomputePoints() {
    final map = <String, double>{};
    for (final row in widget.rows) {
      if (row.exercise.toLowerCase() != selected) continue;
      final value = reps ? row.reps.toDouble() : row.kg;
      if (value > (map[row.day] ?? -1)) map[row.day] = value;
    }
    _peak = map.values.fold<double>(0, (a, b) => a > b ? a : b);
    _points = [
      for (final point in map.entries.take(7).toList().reversed)
        (date: DateTime.parse(point.key), value: point.value),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final bodyOnly = !reps && _peak == 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Workout history')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (dayEntries.isEmpty)
                          const Text(
                            'Save your first set to see your progress here.',
                          )
                        else ...[
                          Text('Progress', style: theme.textTheme.headlineSmall),
                          DropdownButton<String>(
                            isExpanded: true,
                            value: selected,
                            items: [
                              for (final e in exercises.entries)
                                DropdownMenuItem(
                                  value: e.key,
                                  child: Text(
                                    e.value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) => setState(() {
                              selected = value!;
                              _recomputePoints();
                            }),
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Top weight'),
                                selected: !reps,
                                onSelected: (_) => setState(() {
                                  if (!reps) return;
                                  reps = false;
                                  _recomputePoints();
                                }),
                              ),
                              ChoiceChip(
                                label: const Text('Best reps'),
                                selected: reps,
                                onSelected: (_) => setState(() {
                                  if (reps) return;
                                  reps = true;
                                  _recomputePoints();
                                }),
                              ),
                            ],
                          ),
                          if (bodyOnly)
                            const Text(
                              'Bodyweight exercise. Choose Best reps to compare sessions.',
                            )
                          else
                            for (final point in _points)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 92,
                                      child: Text(
                                        dates.formatShortDate(point.date),
                                      ),
                                    ),
                                    Expanded(
                                      child: LinearProgressIndicator(
                                        value: point.value / _peak,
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
                        ],
                      ],
                    ),
                  ),
                ),
                if (dayEntries.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverList.builder(
                      itemCount: dayEntries.length,
                      itemBuilder: (context, index) {
                        final entry = dayEntries[index];
                        return ListTile(
                          title: Text(dates.formatFullDate(entry.date)),
                          subtitle: Text(_summary(entry.sets)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.pop(
                            context,
                            calendarDay(entry.date),
                          ),
                        );
                      },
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
