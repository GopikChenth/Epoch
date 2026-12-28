import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/haptics.dart';
import '../../today/presentation/today_view_model.dart';
import '../../habits/domain/habit_history.dart';
import '../domain/habit_analytics.dart';
import 'consistency_donut.dart';
import 'weekly_calendar.dart';

typedef HabitScope = ({int id, String title, DateTime day});

final _histories = StreamProvider.autoDispose
    .family<List<HabitHistory>, DateTime>(
      (ref, today) => ref.watch(plannerProvider).watchHabits(today),
    );

Future<String?> showAnalytics(
  BuildContext context,
  DateTime today, {
  HabitScope? habit,
}) {
  AppHaptics.select();
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 320);
  return Navigator.of(context).push(
    PageRouteBuilder<String>(
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (_, _, _) => _AnalyticsSheet(today, habit),
      transitionsBuilder: (context, animation, _, child) => SlideTransition(
        textDirection: Directionality.of(context),
        position: Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
        child: child,
      ),
    ),
  );
}

class _AnalyticsSheet extends ConsumerStatefulWidget {
  const _AnalyticsSheet(this.today, this.habit);
  final HabitScope? habit;
  final DateTime today;
  @override
  ConsumerState<_AnalyticsSheet> createState() => _AnalyticsSheetState();
}

class _AnalyticsSheetState extends ConsumerState<_AnalyticsSheet> {
  late DateTime focus = widget.habit?.day ?? widget.today;
  late DateTime week = mondayOf(focus);
  bool yearly = false;

  List<HabitHistory>? _cachedHistories;
  DateTime? _cachedFirst;
  DateTime? _cachedStart;
  DateTime? _cachedEnd;
  HabitAnalytics? _cachedStats;
  DateTime? _cachedWeek;
  List<int>? _cachedWeekCounts;
  HabitHistory? _cachedSingleHistory;
  HabitAnalytics? _cachedLifetime;
  int? _cachedStreak;
  int? _cachedBestStreak;

  void _syncCaches(
    List<HabitHistory> histories,
    DateTime start,
    DateTime end,
    DateTime today,
  ) {
    final sameHistories =
        _cachedHistories != null &&
        _cachedHistories!.length == histories.length &&
        _sameElements(_cachedHistories!, histories);
    if (!sameHistories) {
      _cachedHistories = histories;
      _cachedFirst = histories
          .map((h) => h.firstDay)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      _cachedStats = null;
      _cachedWeekCounts = null;
    }
    if (_cachedStats == null || _cachedStart != start || _cachedEnd != end) {
      _cachedStart = start;
      _cachedEnd = end;
      _cachedStats = HabitAnalytics(histories, start, end, today);
    }
    if (_cachedWeekCounts == null || _cachedWeek != week) {
      _cachedWeek = week;
      _cachedWeekCounts = HabitAnalytics.dailyCounts(histories, week, today);
    }
    final habit = widget.habit;
    if (habit != null) {
      final single = histories.single;
      if (!identical(_cachedSingleHistory, single)) {
        _cachedSingleHistory = single;
        _cachedLifetime = HabitAnalytics(
          [single],
          single.firstDay,
          today,
          today,
        );
        _cachedStreak = single.streak(habit.day, today);
        _cachedBestStreak = single.bestStreak(today);
      }
    }
  }

  static bool _sameElements(List<HabitHistory> a, List<HabitHistory> b) {
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  void move(int by) {
    final target = DateTime.utc(
      focus.year,
      focus.month + by * (yearly ? 12 : 1),
    );
    AppHaptics.select();
    setState(() {
      focus = target.isAfter(widget.today) ? widget.today : target;
      week = mondayOf(focus);
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final habit = widget.habit;
    final source = habit == null
        ? ref.watch(_histories(today))
        : ref
              .watch(habitsForDayProvider(habit.day))
              .whenData(
                (items) => [
                  for (final item in items)
                    if (item.id == habit.id && item.history != null)
                      item.history!,
                ],
              );
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final start = DateTime.utc(focus.year, yearly ? 1 : focus.month);
    final end = DateTime.utc(start.year, start.month + (yearly ? 12 : 1), 0);
    return Scaffold(
      appBar: AppBar(
        title: habit == null ? const Text('Habit analytics') : null,
        actions: [
          if (habit != null) ...[
            IconButton.filledTonal(
              tooltip: 'Delete habit',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => Navigator.pop(context, 'delete'),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              tooltip: 'Edit habit',
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => Navigator.pop(context, 'edit'),
            ),
            const SizedBox(width: 12),
          ],
        ],
        leading: CloseButton(onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: source.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () {
                if (habit == null) {
                  ref.invalidate(_histories(today));
                } else {
                  ref.invalidate(habitsForDayProvider(habit.day));
                }
              },
              child: const Text('Retry loading habits'),
            ),
          ),
          data: (histories) {
            if (histories.isEmpty) {
              return const Center(
                child: Text('Add a habit to start tracking consistency.'),
              );
            }
            _syncCaches(histories, start, end, today);
            final first = _cachedFirst!;
            final stats = _cachedStats!;
            final sunday = week.add(const Duration(days: 6));
            final counts = _cachedWeekCounts!;
            final peak = math.max(1, counts.reduce(math.max));
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  children: [
                    if (habit != null) ...[
                      Text(
                        habit.title,
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1,
                        ),
                      ),
                      _HabitSummary(
                        histories.single,
                        habit.day,
                        today,
                        lifetime: _cachedLifetime!,
                        streak: _cachedStreak!,
                        bestStreak: _cachedBestStreak!,
                      ),
                      const SizedBox(height: 24),
                      WeeklyCalendar(
                        history: histories.single,
                        today: today,
                        initialDay: habit.day,
                      ),
                      const SizedBox(height: 24),
                    ],
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('Monthly')),
                        ButtonSegment(value: true, label: Text('Yearly')),
                      ],
                      selected: {yearly},
                      onSelectionChanged: (s) {
                        AppHaptics.select();
                        setState(() => yearly = s.single);
                      },
                    ),
                    _Period(
                      yearly ? '${focus.year}' : dates.formatMonthYear(focus),
                      previous: start.isAfter(first) ? () => move(-1) : null,
                      next: end.isBefore(today) ? () => move(1) : null,
                    ),
                    _Panel(
                      children: [
                        if (habit == null) ...[
                          Text(
                            'Consistency',
                            style: theme.textTheme.titleLarge,
                          ),
                          ConsistencyDonut(
                            stats: stats,
                            habitCount: habit == null
                                ? histories
                                      .where((h) => !h.firstDay.isAfter(end))
                                      .length
                                : null,
                          ),
                        ] else ...[
                          Text(
                            '${stats.completed} completed · ${stats.missed} missed',
                            style: theme.textTheme.titleMedium,
                          ),
                          LinearProgressIndicator(
                            value: stats.score,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                        Text(
                          stats.total == 0
                              ? 'No goals due in this period.'
                              : 'Protected days are excluded. Weekly goals count up to their target.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _Panel(
                      children: [
                        Text(
                          'Habit heatmap',
                          style: theme.textTheme.titleLarge,
                        ),
                        _Heatmap(stats, focus, today, yearly, (date) {
                          AppHaptics.select();
                          setState(() {
                            focus = date;
                            yearly = false;
                            week = mondayOf(date);
                          });
                        }),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _Panel(
                      children: [
                        Text(
                          'Weekly breakdown',
                          style: theme.textTheme.titleLarge,
                        ),
                        _Period(
                          '${dates.formatShortMonthDay(week)} – ${dates.formatShortMonthDay(sunday)}',
                          previous: week.isAfter(first)
                              ? () => shiftWeek(-7)
                              : null,
                          next: sunday.isBefore(today)
                              ? () => shiftWeek(7)
                              : null,
                        ),
                        Text(
                          habit == null
                              ? '${counts.reduce((a, b) => a + b)} completions'
                              : '${counts.reduce((a, b) => a + b)} / ${histories.single.options.weeklyGoal ?? List.generate(7, (i) => week.add(Duration(days: i))).where(histories.single.options.scheduled).length} this week',
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          spacing: 4,
                          children: List.generate(7, (i) {
                            final date = week.add(Duration(days: i));
                            final future = date.isAfter(today);
                            return Expanded(
                              child: Column(
                                spacing: 8,
                                children: [
                                  Text(future ? '–' : '${counts[i]}'),
                                  Container(
                                    height: 8 + 88 * counts[i] / peak,
                                    decoration: BoxDecoration(
                                      color: counts[i] == 0
                                          ? theme
                                                .colorScheme
                                                .surfaceContainerHighest
                                          : theme.colorScheme.primary,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  Text(dates.narrowWeekdays[date.weekday % 7]),
                                ],
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void shiftWeek(int days) {
    AppHaptics.select();
    setState(() => week = week.add(Duration(days: days)));
  }
}

class _HabitSummary extends StatelessWidget {
  const _HabitSummary(
    this.history,
    this.day,
    this.today, {
    required this.lifetime,
    required this.streak,
    required this.bestStreak,
  });
  final HabitHistory history;
  final DateTime day, today;
  final HabitAnalytics lifetime;
  final int streak;
  final int bestStreak;
  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final unit = history.options.weeklyGoal == null ? 'day' : 'week';
    final monday = mondayOf(day);
    final scheduled = List.generate(
      7,
      (i) => monday.add(Duration(days: i)),
    ).where(history.options.scheduled);
    final count = scheduled.where(history.completed.contains).length;
    final colors = theme.colorScheme;
    String length(int n) => '$n $unit${n == 1 ? "" : "s"}';
    Widget metric(
      IconData icon,
      String label,
      String value, {
      bool highlight = false,
    }) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: highlight
            ? colors.primaryContainer
            : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(highlight ? 22 : 14),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: highlight ? colors.onPrimaryContainer : colors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                Text(
                  value,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (history.options.description.isNotEmpty)
          Text(history.options.description, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 4),
        Text(
          dates.formatFullDate(day),
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        ConsistencyDonut(
          stats: lifetime,
          summary: Column(
            spacing: 4,
            children: [
              metric(
                Icons.local_fire_department_rounded,
                'Current streak',
                length(streak),
                highlight: true,
              ),
              metric(
                Icons.emoji_events_outlined,
                'Best streak',
                length(bestStreak),
              ),
              metric(
                Icons.flag_outlined,
                'Started',
                dates.formatMediumDate(history.firstDay),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            Text(
              'All time · ${lifetime.completed} completed · ${lifetime.missed} missed',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                'Week of ${dates.formatShortMonthDay(monday)} · $count / ${history.options.weeklyGoal ?? scheduled.length}',
                style: theme.textTheme.labelLarge,
              ),
            ),
            Text('Total completions', style: theme.textTheme.labelMedium),
            const SizedBox(width: 8),
            Text(
              '${history.completed.length}',
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card.filled(
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: children,
      ),
    ),
  );
}

class _Period extends StatelessWidget {
  const _Period(this.title, {required this.previous, required this.next});
  final String title;
  final VoidCallback? previous, next;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Previous period',
        onPressed: previous,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Expanded(
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      IconButton(
        tooltip: 'Next period',
        onPressed: next,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ],
  );
}

class _Heatmap extends StatelessWidget {
  const _Heatmap(this.stats, this.focus, this.today, this.yearly, this.select);
  final HabitAnalytics stats;
  final DateTime focus, today;
  final bool yearly;
  final ValueChanged<DateTime> select;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    final peak = stats.activity.values.fold<int>(1, math.max);
    Color shade(int n) => n == 0
        ? colors.surfaceContainerHighest
        : Color.lerp(colors.primaryContainer, colors.primary, n / peak)!;
    Widget yearMonth(int m) {
      final start = DateTime.utc(focus.year, m);
      final length = DateTime.utc(focus.year, m + 1, 0).day;
      final offset = start.weekday - 1;
      return Column(
        spacing: 2,
        children: [
          FittedBox(
            child: Text(
              dates
                  .formatMonthYear(start)
                  .replaceFirst('${start.year}', '')
                  .trim(),
              style: theme.textTheme.labelMedium,
            ),
          ),
          AspectRatio(
            aspectRatio: 7 / 6,
            child: CustomPaint(
              painter: _YearMonthHeatmapPainter(
                year: focus.year,
                month: m,
                length: length,
                offset: offset,
                today: today,
                stats: stats,
                peak: peak,
                futureColor: colors.surfaceContainerLow,
                emptyColor: colors.surfaceContainerHighest,
                lowColor: colors.primaryContainer,
                highColor: colors.primary,
                todayBorderColor: colors.onSurface,
              ),
            ),
          ),
        ],
      );
    }

    Widget month(int m) {
      final start = DateTime.utc(focus.year, m);
      final length = DateTime.utc(focus.year, m + 1, 0).day;
      final offset = start.weekday - 1;
      const gap = 4.0;
      return Column(
        spacing: gap,
        children: [
          Row(
            children: List.generate(
              7,
              (i) => Expanded(
                child: Center(child: Text(dates.narrowWeekdays[(i + 1) % 7])),
              ),
            ),
          ),
          for (var row = 0; row < ((length + offset) / 7).ceil(); row++)
            Row(
              spacing: gap,
              children: List.generate(7, (col) {
                final day = row * 7 + col - offset + 1;
                if (day < 1 || day > length) {
                  return const Expanded(child: AspectRatio(aspectRatio: 1));
                }
                final date = DateTime.utc(focus.year, m, day);
                final count = stats.count(date);
                final future = date.isAfter(today);
                final color = future
                    ? colors.surfaceContainerLow
                    : shade(count);
                final box = AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(10),
                      border: date == today
                          ? Border.all(color: colors.onSurface, width: 2)
                          : null,
                    ),
                    child: Text(
                      '$day',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: future
                            ? colors.outline
                            : ThemeData.estimateBrightnessForColor(color) ==
                                  Brightness.dark
                            ? Colors.white
                            : Colors.black,
                      ),
                    ),
                  ),
                );
                if (future) return Expanded(child: box);
                return Expanded(
                  child: Tooltip(
                    message: '${dates.formatFullDate(date)} · $count completed',
                    child: InkWell(onTap: () => select(date), child: box),
                  ),
                );
              }),
            ),
        ],
      );
    }

    return Column(
      spacing: 12,
      children: [
        if (!yearly)
          month(focus.month)
        else
          LayoutBuilder(
            builder: (context, limits) {
              final columns = limits.maxWidth < 440 ? 3 : 4;
              return Wrap(
                spacing: 8,
                runSpacing: 12,
                children: List.generate(12, (i) {
                  final date = DateTime.utc(focus.year, i + 1);
                  return SizedBox(
                    width: (limits.maxWidth - 8 * (columns - 1)) / columns,
                    child: Semantics(
                      label: dates.formatMonthYear(date),
                      button: true,
                      child: InkWell(
                        onTap: date.isAfter(today) ? null : () => select(date),
                        child: yearMonth(i + 1),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('0'),
            for (var n = 0; n <= math.min(peak, 4); n++)
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: shade((n * peak / math.min(peak, 4)).round()),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            Text('$peak completed'),
          ],
        ),
      ],
    );
  }
}

class _YearMonthHeatmapPainter extends CustomPainter {
  const _YearMonthHeatmapPainter({
    required this.year,
    required this.month,
    required this.length,
    required this.offset,
    required this.today,
    required this.stats,
    required this.peak,
    required this.futureColor,
    required this.emptyColor,
    required this.lowColor,
    required this.highColor,
    required this.todayBorderColor,
  });

  final int year, month, length, offset, peak;
  final DateTime today;
  final HabitAnalytics stats;
  final Color futureColor, emptyColor, lowColor, highColor, todayBorderColor;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.0;
    const radius = Radius.circular(2);
    final cell = (size.width - gap * 6) / 7;
    final fill = Paint();
    final border = Paint()
      ..color = todayBorderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var row = 0; row < 6; row++) {
      for (var col = 0; col < 7; col++) {
        final day = row * 7 + col - offset + 1;
        if (day < 1 || day > length) continue;
        final date = DateTime.utc(year, month, day);
        final rect = Rect.fromLTWH(
          col * (cell + gap),
          row * (cell + gap),
          cell,
          cell,
        );
        final rrect = RRect.fromRectAndRadius(rect, radius);
        if (date.isAfter(today)) {
          fill.color = futureColor;
        } else {
          final count = stats.count(date);
          fill.color = count == 0
              ? emptyColor
              : Color.lerp(lowColor, highColor, count / peak)!;
        }
        canvas.drawRRect(rrect, fill);
        if (date == today) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect.deflate(1), radius),
            border,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_YearMonthHeatmapPainter old) =>
      old.year != year ||
      old.month != month ||
      old.today != today ||
      old.stats != stats ||
      old.peak != peak ||
      old.futureColor != futureColor ||
      old.emptyColor != emptyColor ||
      old.lowColor != lowColor ||
      old.highColor != highColor ||
      old.todayBorderColor != todayBorderColor;
}
