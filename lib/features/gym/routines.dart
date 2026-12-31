part of 'gym_screen.dart';

final _routines = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.gymRoutines).watch();
});

List<String> _names(GymRoutine routine) =>
    (jsonDecode(routine.exercises) as List).cast<String>();

const _library = {
  'Chest': ['Bench press', 'Incline dumbbell press', 'Push-up', 'Chest fly'],
  'Back': [
    'Pull-up',
    'Lat pulldown',
    'Barbell row',
    'Seated cable row',
    'Deadlift',
  ],
  'Legs': [
    'Squat',
    'Leg press',
    'Lunge',
    'Romanian deadlift',
    'Leg curl',
    'Leg extension',
    'Calf raise',
    'Hip thrust',
  ],
  'Shoulders': ['Overhead press', 'Lateral raise', 'Face pull'],
  'Arms': ['Biceps curl', 'Hammer curl', 'Triceps pushdown', 'Dip'],
  'Core': ['Crunch', 'Leg raise', 'Sit-up'],
};

Future<String?> _chooseExercise(BuildContext context, Iterable<String> saved) {
  final choices = <String, String>{
    for (final item in saved) item: 'Your exercises',
    for (final entry in _library.entries)
      for (final name in entry.value) name: entry.key,
  };
  String query = '';
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final lower = query.toLowerCase();
        final matches = choices.entries
            .where((e) => '${e.key} ${e.value}'.toLowerCase().contains(lower))
            .toList();
        final showCustom =
            query.isNotEmpty &&
            !choices.keys.any((e) => e.toLowerCase() == lower);
        return AlertDialog(
          title: const Text('Exercises'),
          content: SizedBox(
            width: 400,
            height: 400,
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Exercise or muscle group',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) => update(() => query = value.trim()),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: matches.length + (showCustom ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (showCustom && index == 0) {
                        return ListTile(
                          leading: const Icon(Icons.add),
                          title: Text('Use “$query”'),
                          onTap: () => Navigator.pop(context, query),
                        );
                      }
                      final item = matches[showCustom ? index - 1 : index];
                      return ListTile(
                        title: Text(item.key),
                        subtitle: Text(item.value),
                        onTap: () => Navigator.pop(context, item.key),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    ),
  );
}

class _RoutineEditor extends StatefulWidget {
  const _RoutineEditor(this.routine, this.saved);
  final GymRoutine? routine;
  final Iterable<String> saved;
  @override
  State<_RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends State<_RoutineEditor> {
  late String name = widget.routine?.name ?? '';
  late final exercises = widget.routine == null
      ? <String>[]
      : _names(widget.routine!).toList();
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.routine == null ? 'New routine' : 'Edit routine'),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: name,
            decoration: const InputDecoration(labelText: 'Routine name'),
            onChanged: (value) => setState(() => name = value.trim()),
          ),
          for (final (i, exercise) in exercises.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(exercise),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (i > 0)
                    IconButton(
                      tooltip: 'Move up',
                      icon: const Icon(Icons.arrow_upward),
                      onPressed: () => setState(
                        () => exercises.insert(i - 1, exercises.removeAt(i)),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Remove exercise',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => exercises.removeAt(i)),
                  ),
                ],
              ),
            ),
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add exercise'),
            onPressed: () async {
              final selected = await _chooseExercise(context, widget.saved);
              if (!mounted ||
                  selected == null ||
                  exercises.any(
                    (e) => e.toLowerCase() == selected.toLowerCase(),
                  )) {
                return;
              }
              setState(() => exercises.add(selected));
            },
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
        onPressed: name.isEmpty || exercises.isEmpty
            ? null
            : () => Navigator.pop(context, (name, jsonEncode(exercises))),
        child: const Text('Save routine'),
      ),
    ],
  );
}
