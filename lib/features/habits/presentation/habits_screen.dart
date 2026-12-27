import 'package:flutter/material.dart';
import '../../today/domain/plan.dart';
import '../../today/presentation/planner_page.dart';
import 'habit_card.dart';
import '../../../shared/spacing.dart';

class HabitsScreen extends StatelessWidget {
  const HabitsScreen({
    super.key,
    required this.day,
    required this.today,
    required this.onSelect,
  });

  final DateTime day, today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) => PlannerPage(
    kind: Kind.habit,
    day: day,
    today: today,
    select: onSelect,
    buildList:
        (
          items, {
          required onToggle,
          required onEdit,
          required onDelete,
        }) => Column(
          spacing: Spacing.compact,
          children: [
            for (final item in items)
              HabitCard(
                key: ValueKey(item.id),
                id: item.id,
                title: item.title,
                history: item.history!,
                day: day,
                today: today,
                onSelect: (date) async {
                  final history = item.history!;
                  if (!date.isAfter(today) &&
                      (history.completed.contains(date) ||
                          history.amounts.containsKey(date))) {
                    onToggle(item, date);
                    return;
                  }
                  if (!history.options.scheduled(date)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Scheduled rest day')),
                    );
                    return;
                  }
                  if (date.isAfter(today)) {
                    onSelect(date);
                    return;
                  }
                  if (!date.isBefore(history.firstDay)) {
                    onToggle(item, date);
                    return;
                  }
                  final label = MaterialLocalizations.of(
                    context,
                  ).formatFullDate(date);
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialog) => AlertDialog(
                      title: const Text('Log an earlier day?'),
                      content: Text(
                        'Record “${item.title}” on $label and move its start date to that day.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialog),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialog, true),
                          child: Text(
                            item.history!.options.target == null
                                ? 'Mark complete'
                                : 'Enter total',
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && context.mounted) {
                    onToggle(item, date);
                  }
                },
                onToggle: () => onToggle(item),
                onEdit: () => onEdit(item),
                onDelete: () => onDelete(item),
              ),
          ],
        ),
  );
}
