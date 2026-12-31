import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/time/day.dart';
import '../../today/domain/plan.dart';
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
    final tasks = ref.watch(tasksForDayProvider(day));
    final items = tasks.asData?.value ?? const <Item>[];
    final reminders =
        items
            .where((item) => !item.done && item.reminderMinutes != null)
            .toList()
          ..sort((a, b) => a.reminderMinutes!.compareTo(b.reminderMinutes!));
    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, showTitle ? 16 : 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTitle) ...[
            Text('Task overview', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
          ],
          TaskDaySummary(
            day: day,
            today: today,
            onSelect: onSelect,
            tasks: tasks,
            retry: () => ref.invalidate(tasksForDayProvider(day)),
          ),
          const SizedBox(height: 4),
          Material(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(8),
              bottom: Radius.circular(28),
            ),
            clipBehavior: Clip.antiAlias,
            child: CalendarDatePicker(
              key: ValueKey(day),
              initialDate: day,
              currentDate: today,
              firstDate: DateTime(1),
              lastDate: DateTime(9999, 12, 31),
              onDateChanged: (date) => onSelect(calendarDay(date)),
            ),
          ),
          if (tasks.hasValue) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Reminders', style: theme.textTheme.titleMedium),
                ),
                if (reminders.isNotEmpty)
                  Text(
                    '${reminders.length}',
                    style: theme.textTheme.labelLarge,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (reminders.isEmpty)
              Text(
                'No pending reminders',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            for (final item in reminders)
              _ReminderRow(
                item: item,
                first: item == reminders.first,
                last: item == reminders.last,
              ),
          ],
        ],
      ),
    );
  }
}

class TaskDaySummary extends StatelessWidget {
  const TaskDaySummary({
    super.key,
    this.standalone = false,
    required this.day,
    required this.today,
    required this.onSelect,
    required this.tasks,
    required this.retry,
  });

  final DateTime day, today;
  final ValueChanged<DateTime> onSelect;
  final AsyncValue<List<Item>> tasks;
  final bool standalone;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    final heading = switch (day.difference(today).inDays) {
      -1 => 'Yesterday',
      0 => 'Today',
      1 => 'Tomorrow',
      _ => dates.formatMediumDate(day),
    };
    return Material(
      color: colors.primaryContainer,
      borderRadius: standalone
          ? BorderRadius.circular(28)
          : const BorderRadius.vertical(
              top: Radius.circular(28),
              bottom: Radius.circular(8),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 16),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              color: colors.onPrimaryContainer,
              onPressed: day.isAfter(DateTime.utc(1))
                  ? () => onSelect(day.subtract(const Duration(days: 1)))
                  : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: tasks.when(
                loading: () => const SizedBox(
                  height: 68,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => TextButton(
                  onPressed: retry,
                  child: const Text('Retry loading tasks'),
                ),
                data: (items) => _DayProgress(
                  heading: heading,
                  done: items.where((item) => item.done).length,
                  total: items.length,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              color: colors.onPrimaryContainer,
              onPressed: day.isBefore(DateTime.utc(9999, 12, 31))
                  ? () => onSelect(day.add(const Duration(days: 1)))
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayProgress extends StatelessWidget {
  const _DayProgress({
    required this.heading,
    required this.done,
    required this.total,
  });
  final String heading;
  final int done, total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ring = _ProgressRing(done: done, total: total);
    return LayoutBuilder(
      builder: (context, bounds) {
        final stack =
            bounds.maxWidth <
            84 + 9 * MediaQuery.textScalerOf(context).scale(14);
        final label = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: stack
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              textAlign: stack ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$done of $total completed',
              textAlign: stack ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
          ],
        );
        if (stack) {
          return Column(children: [ring, const SizedBox(height: 8), label]);
        }
        return Row(
          children: [
            ring,
            const SizedBox(width: 16),
            Expanded(child: label),
          ],
        );
      },
    );
  }
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.done, required this.total});
  final int done, total;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fraction = total == 0 ? 0.0 : done / total;
    return SizedBox.square(
      dimension: 68,
      child: ExcludeSemantics(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: TweenAnimationBuilder<double>(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  tween: Tween(begin: 0.0, end: fraction),
                  builder: (_, value, _) => CircularProgressIndicator(
                    value: value,
                    color: colors.onPrimaryContainer,
                    backgroundColor: colors.onPrimaryContainer.withValues(
                      alpha: 0.14,
                    ),
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                  ),
                ),
              ),
            ),
            if (total == 0 || done == total)
              Icon(
                total == 0 ? Icons.event_note_rounded : Icons.done_all_rounded,
                color: colors.onPrimaryContainer,
              )
            else
              SizedBox(
                width: 46,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${done * 100 ~/ total}%',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.item,
    required this.first,
    required this.last,
  });
  final Item item;
  final bool first, last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minutes = item.reminderMinutes!;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(first ? 20 : 6),
          bottom: Radius.circular(last ? 20 : 6),
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Flexible(
            flex: 2,
            child: Text(
              TimeOfDay(
                hour: minutes ~/ 60,
                minute: minutes % 60,
              ).format(context),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 4,
            child: Text(item.title, style: theme.textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}
