import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../domain/habit_history.dart';
import '../../../shared/haptics.dart';

class HabitCard extends StatelessWidget {
  const HabitCard({
    super.key,
    required this.title,
    required this.history,
    required this.day,
    required this.today,
    required this.onToggle,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final String title;
  final HabitHistory history;
  final DateTime day, today;
  final VoidCallback onToggle, onEdit, onDelete;
  final ValueChanged<DateTime> onSelect;

  DateTime get monday => day.subtract(Duration(days: day.weekday - 1));
  int get streak => history.streak(day, today);
  String get streakUnit => history.options.weeklyGoal == null ? 'day' : 'week';

  void showStats(BuildContext context) async {
    AppHaptics.select();
    final scheduled = List.generate(
      7,
      (i) => monday.add(Duration(days: i)),
    ).where(history.options.scheduled);
    final weekCount = scheduled.where(history.completed.contains).length;
    final dates = MaterialLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  title,
                  style: Theme.of(sheet).textTheme.headlineSmall,
                ),
                subtitle: Text(dates.formatFullDate(day)),
              ),
              if (history.options.description.isNotEmpty)
                ListTile(title: Text(history.options.description)),
              ListTile(
                leading: const Icon(Icons.local_fire_department_rounded),
                title: const Text('Streak'),
                trailing: Text('$streak $streakUnit${streak == 1 ? "" : "s"}'),
              ),
              ListTile(
                leading: const Icon(Icons.date_range_rounded),
                title: Text('Week of ${dates.formatShortMonthDay(monday)}'),
                trailing: Text(
                  '$weekCount / ${history.options.weeklyGoal ?? scheduled.length}',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.done_all_rounded),
                title: const Text('Total completions'),
                trailing: Text('${history.completed.length}'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit habit'),
                onTap: () => Navigator.pop(sheet, 'edit'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete habit'),
                onTap: () => Navigator.pop(sheet, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (action == 'edit') onEdit();
    if (action == 'delete') onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = colors.onSurface;
    final accent = colors.primary;
    final minutes = history.timeMinutes;
    final done = history.completed.contains(day);
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Material(
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggle,
        onLongPress: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Semantics(
                    checked: done,
                    child: IconButton(
                      tooltip: done ? 'Undo $title' : 'Complete $title',
                      onPressed: onToggle,
                      icon: AnimatedSwitcher(
                        duration: motion,
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: _ShapeIcon(
                          key: ValueKey(done),
                          sides: 5,
                          size: 25,
                          color: done ? accent : ink,
                          outlined: !done,
                          child: done
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 15,
                                  color: colors.onPrimary,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium!.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (history.options.weeklyGoal case final weekly?)
                          Text(
                            '${history.completed.where((d) => !d.isBefore(monday) && d.isBefore(monday.add(const Duration(days: 7)))).length} / $weekly this week',
                            style: theme.textTheme.bodySmall,
                          ),
                        if (history.recovery[day] case final reason?)
                          Text(
                            'Streak protected · ${reason.name}',
                            style: theme.textTheme.bodySmall,
                          ),
                        if (history.options.target case final goal?)
                          Text(
                            '${history.amounts[day] ?? (done ? goal : 0)} / ${history.options.format(goal)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        Text(
                          minutes == null
                              ? 'Any time'
                              : TimeOfDay(
                                  hour: minutes ~/ 60,
                                  minute: minutes % 60,
                                ).format(context),
                          style: theme.textTheme.bodySmall!.copyWith(
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.local_fire_department_rounded,
                    color: streak > 0 ? accent : ink,
                    size: 23,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$streak',
                    semanticsLabel: '$streak $streakUnit streak',
                    style: theme.textTheme.bodySmall!.copyWith(color: ink),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Stats for $title',
                    onPressed: () => showStats(context),
                    icon: _ShapeIcon(
                      sides: 6,
                      size: 40,
                      color: colors.primaryContainer,
                      child: Icon(
                        Icons.insert_chart_rounded,
                        color: colors.onPrimaryContainer,
                        size: 21,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: _HabitCalendar(
                  history: history,
                  day: day,
                  today: today,
                  onSelect: onSelect,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HabitCalendar extends StatefulWidget {
  const _HabitCalendar({
    required this.history,
    required this.day,
    required this.today,
    required this.onSelect,
  });

  final HabitHistory history;
  final DateTime day, today;
  final ValueChanged<DateTime> onSelect;

  @override
  State<_HabitCalendar> createState() => _HabitCalendarState();
}

class _HabitCalendarState extends State<_HabitCalendar> {
  DateTime _monday(DateTime date) =>
      date.subtract(Duration(days: date.weekday - 1));
  // Match the date picker's lower bound. Pages are built only as needed.
  static final firstWeek = DateTime.utc(1, 1, 1);
  int get selectedWeek => _monday(widget.day).difference(firstWeek).inDays ~/ 7;
  late int visibleWeek = selectedWeek;
  late final _controller = PageController(
    initialPage: selectedWeek,
    keepPage: false,
  );

  @override
  void didUpdateWidget(covariant _HabitCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_monday(oldWidget.day) != _monday(widget.day) &&
        _controller.hasClients) {
      visibleWeek = selectedWeek;
      _controller.jumpToPage(selectedWeek);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = colors.onSurface;
    final dates = MaterialLocalizations.of(context);
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final lastDate = widget.day.isAfter(widget.today)
        ? widget.day
        : widget.today;
    final weekCount = _monday(lastDate).difference(firstWeek).inDays ~/ 7 + 1;
    return SizedBox(
      height: (MediaQuery.textScalerOf(context).scale(25) * 1.4 + 8).clamp(
        48.0,
        double.infinity,
      ),
      child: PageView.builder(
        onPageChanged: (week) {
          if (week != visibleWeek) AppHaptics.select();
          visibleWeek = week;
        },
        controller: _controller,
        itemCount: weekCount,
        allowImplicitScrolling: true,
        scrollBehavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {
            ...ScrollConfiguration.of(context).dragDevices,
            PointerDeviceKind.mouse,
          },
        ),
        itemBuilder: (context, page) {
          final week = firstWeek.add(Duration(days: page * 7));
          return Row(
            children: List.generate(7, (index) {
              final date = week.add(Duration(days: index));
              final checked = widget.history.completed.contains(date);
              final color = !widget.history.options.scheduled(date)
                  ? colors.onSurface.withValues(alpha: .38)
                  : checked
                  ? colors.onSecondaryContainer
                  : ink;
              return Expanded(
                child: Semantics(
                  selected: widget.day == date,
                  checked: checked,
                  label: dates.formatFullDate(date),
                  child: InkWell(
                    onTap: () => widget.onSelect(date),
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: motion,
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: widget.history.recovery.containsKey(date)
                            ? colors.tertiaryContainer
                            : checked
                            ? colors.secondaryContainer
                            : date == widget.day
                            ? ink.withValues(alpha: .08)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${date.day}',
                            style: TextStyle(
                              color: color,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              const [
                                'MON',
                                'TUE',
                                'WED',
                                'THU',
                                'FRI',
                                'SAT',
                                'SUN',
                              ][index],
                              style: TextStyle(color: color, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

class _ShapeIcon extends StatelessWidget {
  const _ShapeIcon({
    super.key,
    required this.sides,
    required this.size,
    required this.color,
    this.outlined = false,
    this.child,
  });

  final int sides;
  final double size;
  final Color color;
  final bool outlined;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RoundedPolygon(sides, color, outlined),
    child: SizedBox.square(
      dimension: size,
      child: Center(child: child),
    ),
  );
}

class _RoundedPolygon extends CustomPainter {
  const _RoundedPolygon(this.sides, this.color, this.outlined);

  final int sides;
  final Color color;
  final bool outlined;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - (outlined ? 2 : 0);
    final points = List.generate(sides, (index) {
      final angle = -math.pi / 2 + index * 2 * math.pi / sides;
      return center + Offset(math.cos(angle), math.sin(angle)) * radius;
    });
    final path = Path();
    for (var index = 0; index < sides; index++) {
      final corner = points[index];
      final start = Offset.lerp(corner, points[(index - 1) % sides], .24)!;
      final end = Offset.lerp(corner, points[(index + 1) % sides], .24)!;
      if (index == 0) {
        path.moveTo(start.dx, start.dy);
      } else {
        path.lineTo(start.dx, start.dy);
      }
      path.quadraticBezierTo(corner.dx, corner.dy, end.dx, end.dy);
    }
    canvas.drawPath(
      path..close(),
      Paint()
        ..color = color
        ..style = outlined ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_RoundedPolygon oldDelegate) =>
      sides != oldDelegate.sides ||
      color != oldDelegate.color ||
      outlined != oldDelegate.outlined;
}
