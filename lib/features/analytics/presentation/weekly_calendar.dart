import 'package:expressive_ui_kit/expressive_ui_kit.dart';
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
                    ? 18
                    : protected != null
                    ? 8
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
                fontWeight: current || done ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    Widget legendChip(Color color, String label, {bool square = false}) =>
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: ShapeDecoration(
            color: colors.surfaceContainerHigh,
            shape: const StadiumBorder(),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(square ? 3 : 5),
                ),
              ),
              Text(label, style: theme.textTheme.labelSmall),
            ],
          ),
        );

    return Card.filled(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MECorners.extraLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        'Weekly progress',
                        style: METypography.emphasize(
                          theme.textTheme.titleLarge!,
                        ),
                      ),
                      Text(
                        '${dates.formatShortMonthDay(first)} – ${dates.formatMediumDate(end)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                MEIconButton(
                  tooltip: 'Earlier week',
                  size: MEButtonSize.extraSmall,
                  width: MEIconButtonWidth.narrow,
                  onPressed: first.isAfter(h.firstDay) ? () => move(-1) : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                const SizedBox(width: 6),
                MEIconButton(
                  tooltip: 'Later week',
                  size: MEButtonSize.extraSmall,
                  width: MEIconButtonWidth.narrow,
                  onPressed: last.isBefore(mondayOf(widget.today))
                      ? () => move(1)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 2),
            RepaintBoundary(
              child: Column(
                spacing: 4,
                children: [
                  for (int row = 0; row < 7; row++)
                    Row(
                      spacing: 4,
                      children: [
                        SizedBox(
                          width: 22,
                          child: Center(
                            child: Text(
                              dates.narrowWeekdays[(row + 1) % 7],
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        for (int col = 0; col < 7; col++)
                          cell(first.add(Duration(days: col * 7 + row))),
                      ],
                    ),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                legendChip(colors.primary, 'Completed'),
                legendChip(
                  colors.tertiaryContainer,
                  'Protected',
                  square: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
