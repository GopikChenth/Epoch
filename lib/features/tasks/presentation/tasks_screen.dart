import 'package:flutter/material.dart';
import 'package:expressive_ui_kit/expressive_ui_kit.dart';
import '../../today/domain/plan.dart';
import '../../today/presentation/planner_page.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({
    super.key,
    required this.day,
    required this.today,
    required this.onSelect,
    this.showOverview = true,
  });

  final DateTime day, today;
  final ValueChanged<DateTime> onSelect;
  final bool showOverview;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PlannerPage(
      showOverview: widget.showOverview,
      kind: Kind.task,
      day: widget.day,
      today: widget.today,
      select: widget.onSelect,
      buildSliver:
          (
            items, {
            required onToggle,
            required onEdit,
            required onDelete,
          }) => SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 2),
            itemBuilder: (context, index) {
              final item = items[index];
              final position = items.length == 1
                  ? MEListPosition.only
                  : index == 0
                  ? MEListPosition.first
                  : index == items.length - 1
                  ? MEListPosition.last
                  : MEListPosition.middle;
              return MEListTile(
                key: ValueKey(item.id),
                position: position,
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
              );
            },
          ),
    );
  }
}
