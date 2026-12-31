import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/time/day.dart';
import '../../today/presentation/today_view_model.dart';

Future<DateTime?> showTaskOverview(
  BuildContext context,
  DateTime day,
  DateTime today,
) {
  var selected = day;
  return Navigator.of(context).push<DateTime>(
    MaterialPageRoute(
      builder: (context) => StatefulBuilder(
        builder: (context, update) => Scaffold(
          appBar: AppBar(
            leading: const CloseButton(),
            title: const Text('Task overview'),
            actions: [
              if (selected != today)
                TextButton(
                  onPressed: () => update(() => selected = today),
                  child: const Text('Today'),
                ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: TaskOverview(
                  showTitle: false,
                  day: selected,
                  today: today,
                  onSelect: (date) => update(() => selected = date),
                ),
              ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(context, selected),
              icon: const Icon(Icons.checklist_rounded),
              label: Text(
                'View tasks · ${MaterialLocalizations.of(context).formatMediumDate(selected)}',
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class TaskOverview extends ConsumerWidget {
  const TaskOverview({
    super.key,
    required this.day,
    required this.today,
    required this.onSelect,
    this.showTitle = true,
  });

  final DateTime day, today;
  final ValueChanged<DateTime> onSelect;
  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dates = MaterialLocalizations.of(context);
    final tasks = ref.watch(tasksForDayProvider(day));
    return ListView(
      primary: false,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        if (showTitle)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('Task overview', style: theme.textTheme.titleLarge),
          ),
        tasks.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(tasksForDayProvider(day)),
            child: const Text('Retry loading tasks'),
          ),
          data: (items) {
            final done = items.where((item) => item.done).length;
            final reminders =
                items
                    .where((item) => !item.done && item.reminderMinutes != null)
                    .toList()
                  ..sort(
                    (a, b) => a.reminderMinutes!.compareTo(b.reminderMinutes!),
                  );
            return Card.filled(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      day == today ? 'Today' : dates.formatMediumDate(day),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '$done of ${items.length} completed',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                      value: items.isEmpty ? 0 : done / items.length,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      items.isEmpty
                          ? 'Pick a date to plan a task.'
                          : done == items.length
                          ? 'All tasks complete'
                          : '${items.length - done} remaining',
                    ),
                    if (reminders.isNotEmpty) ...[
                      const Divider(height: 32),
                      Text('Reminders', style: theme.textTheme.titleMedium),
                      for (final item in reminders)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                TimeOfDay(
                                  hour: item.reminderMinutes! ~/ 60,
                                  minute: item.reminderMinutes! % 60,
                                ).format(context),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Card.filled(
          margin: EdgeInsets.zero,
          child: CalendarDatePicker(
            key: ValueKey(day),
            initialDate: day,
            currentDate: today,
            firstDate: DateTime(1),
            lastDate: DateTime(9999, 12, 31),
            onDateChanged: (date) => onSelect(calendarDay(date)),
          ),
        ),
      ],
    );
  }
}
