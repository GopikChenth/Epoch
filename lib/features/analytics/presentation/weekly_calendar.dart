import 'package:flutter/material.dart';
import '../../../shared/haptics.dart';
import '../../habits/domain/habit_history.dart';
import '../domain/habit_analytics.dart';

class WeeklyCalendar extends StatefulWidget {
  const WeeklyCalendar({
    super.key,
    required this.history,
    required this.today,
    required this.initialDay,
  });
  final HabitHistory history;
  final DateTime today, initialDay;
  @override
  State<WeeklyCalendar> createState() => _WeeklyCalendarState();
}

class _WeeklyCalendarState extends State<WeeklyCalendar> {
  late DateTime last = mondayOf(widget.initialDay);
  void move(int by) {
    AppHaptics.select();
    setState(() => last = last.add(Duration(days: 7 * by)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    final first = last.subtract(const Duration(days: 42));
    final end = last.add(const Duration(days: 6));
    final h = widget.history;
    Widget cell(DateTime d) {
      final done = h.completed.contains(d);
      final protected = h.recovery[d];
      final inactive =
          d.isBefore(h.firstDay) ||
          d.isAfter(widget.today) ||
          !h.options.scheduled(d);
      final current = d == widget.today;
      final bg = done
          ? colors.primary
          : protected != null
          ? colors.tertiaryContainer
          : inactive
          ? Colors.transparent
          : colors.surfaceContainerHighest;
      final ink = done
          ? colors.onPrimary
          : protected != null
          ? colors.onTertiaryContainer
          : inactive
          ? colors.outline
          : colors.onSurface;
      final status = done
          ? 'Completed'
          : protected?.name ??
                (inactive ? 'Outside schedule' : 'No completion');
      return Expanded(
        child: Tooltip(
          message: '${dates.formatFullDate(d)} · $status',
          child: Container(
            alignment: Alignment.center,
            height: 36,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(
                done
                    ? 24
                    : protected != null
                    ? 6
                    : 12,
              ),
              border: current
                  ? Border.all(
                      color: done ? colors.onPrimary : colors.primary,
                      width: 2,
                    )
                  : null,
            ),
            child: Text(
              '${d.day}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: ink,
                fontWeight: current ? FontWeight.bold : null,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Weekly progress',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Earlier week',
              onPressed: first.isAfter(h.firstDay) ? () => move(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton.filledTonal(
              tooltip: 'Later week',
              onPressed: last.isBefore(mondayOf(widget.today))
                  ? () => move(1)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Text(
          '${dates.formatShortMonthDay(first)} – ${dates.formatMediumDate(end)}',
          style: theme.textTheme.labelMedium,
        ),
        for (int row = 0; row < 7; row++)
          Row(
            spacing: 4,
            children: [
              SizedBox(
                width: 24,
                child: Center(
                  child: Text(
                    dates.narrowWeekdays[(row + 1) % 7],
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                ),
              ),
              for (int col = 0; col < 7; col++)
                cell(first.add(Duration(days: col * 7 + row))),
            ],
          ),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(Icons.circle, size: 12, color: colors.primary),
            const Text('Completed'),
            Icon(
              Icons.square_rounded,
              size: 14,
              color: colors.tertiaryContainer,
            ),
            const Text('Protected'),
          ],
        ),
      ],
    );
  }
}
