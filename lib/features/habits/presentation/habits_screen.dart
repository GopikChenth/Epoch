import 'package:flutter/material.dart';
import '../../today/domain/plan.dart';
import '../../today/presentation/planner_page.dart';
import 'habit_card.dart';
import '../../settings/preferences.dart';
import '../../gym/gym_screen.dart';
import '../../../shared/spacing.dart';

class HabitsScreen extends StatefulWidget {
  const HabitsScreen({
    super.key,
    required this.today,
    this.showOverview = true,
  });

  final DateTime today;
  final bool showOverview;

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final today = widget.today;
    final day = today;
    return ListenableBuilder(
      listenable: preferences.gymListenable,
      builder: (context, _) => PlannerPage(
        showOverview: widget.showOverview,
        headerCard: preferences.advancedGym
            ? GymCard(day: day, today: today)
            : null,
        kind: Kind.habit,
        day: day,
        today: today,
        buildSliver:
            (
              items, {
              required onToggle,
              required onEdit,
              required onDelete,
            }) => SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: Spacing.compact),
              itemBuilder: (context, index) {
                final item = items[index];
                return HabitCard(
                  key: ValueKey(item.id),
                  id: item.id,
                  title: item.title,
                  history: item.history!,
                  day: day,
                  today: today,
                  onSelect: (date) async {
                    final history = item.history!;
                    if (date.isAfter(today)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'You can only log today or an earlier day.',
                          ),
                        ),
                      );
                      return;
                    }
                    if (history.completed.contains(date) ||
                        history.amounts.containsKey(date)) {
                      onToggle(item, date);
                      return;
                    }
                    if (!history.options.scheduled(date)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Scheduled rest day')),
                      );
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
                );
              },
            ),
      ),
    );
  }
}
