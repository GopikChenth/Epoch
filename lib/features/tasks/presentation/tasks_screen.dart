import 'package:flutter/material.dart';
import 'package:expressive_ui_kit/expressive_ui_kit.dart';
import '../../today/domain/plan.dart';
import '../../today/presentation/planner_page.dart';

class TasksScreen extends StatelessWidget {
  const TasksScreen({
    super.key,
    required this.day,
    required this.today,
    required this.onSelect,
  });

  final DateTime day, today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) => PlannerPage(
    kind: Kind.task,
    day: day,
    today: today,
    select: onSelect,
    buildList:
        (
          items, {
          required onToggle,
          required onEdit,
          required onDelete,
        }) => MEListGroup(
          children: [
            for (final item in items)
              MEListTile(
                key: ValueKey(item.id),
                title: Text(
                  item.title,
                  style: TextStyle(
                    decoration: item.done ? TextDecoration.lineThrough : null,
                    color: item.done
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : null,
                  ),
                ),
                subtitle: item.reminderMinutes == null || item.done
                    ? null
                    : Text(
                        'Reminder · ${TimeOfDay(hour: item.reminderMinutes! ~/ 60, minute: item.reminderMinutes! % 60).format(context)}',
                      ),
                onPressed: () => onToggle(item),
                onLongPress: () => onEdit(item),
                leading: Checkbox(
                  value: item.done,
                  semanticLabel: item.title,
                  onChanged: (_) => onToggle(item),
                ),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Options for ${item.title}',
                  onSelected: (value) =>
                      value == 'edit' ? onEdit(item) : onDelete(item),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ),
          ],
        ),
  );
}
