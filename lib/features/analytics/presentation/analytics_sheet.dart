import 'dart:math' as math;
import 'package:expressive_ui_kit/expressive_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/haptics.dart';
import '../../../shared/skeleton.dart';
import '../../today/presentation/today_view_model.dart';
import '../../gym/gym_progress.dart';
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

class HabitOverview extends StatelessWidget {
  const HabitOverview(this.today, {super.key});
  final DateTime today;

  @override
  Widget build(BuildContext context) =>
      _AnalyticsSheet(today, null, embedded: true);
}

class _AnalyticsSheet extends ConsumerStatefulWidget {
  const _AnalyticsSheet(this.today, this.habit, {this.embedded = false});
  final bool embedded;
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
      _cachedFirst = histories.isEmpty
          ? today
          : histories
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
    final colors = theme.colorScheme;
    final start = DateTime.utc(focus.year, yearly ? 1 : focus.month);
    final end = DateTime.utc(start.year, start.month + (yearly ? 12 : 1), 0);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: habit == null
            ? Text(
                widget.embedded ? 'Habit overview' : 'Habit analytics',
                style: METypography.emphasize(theme.textTheme.titleLarge!),
              )
            : null,
        actions: [
          if (habit != null) ...[
            MEIconButton(
              tooltip: 'Delete habit',
              variant: MEButtonVariant.tonal,
              size: MEButtonSize.small,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => Navigator.pop(context, 'delete'),
            ),
            const SizedBox(width: 8),
            MEIconButton(
              tooltip: 'Edit habit',
              variant: MEButtonVariant.filled,
              size: MEButtonSize.small,
              width: MEIconButtonWidth.wide,
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => Navigator.pop(context, 'edit'),
            ),
            const SizedBox(width: 16),
          ],
        ],
        leading: widget.embedded
            ? null
            : CloseButton(onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: source.when(
          loading: () => AnalyticsSkeleton(
            habit: habit != null,
            embedded: widget.embedded,
          ),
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
          data: (records) {
            final gym = habit == null
                ? ref.watch(gymHistoryProvider(today))
                : null;
            final histories = gym == null || gym.firstDay.isAfter(today)
                ? records
                : [...records, gym];
            if (histories.isEmpty && !widget.embedded) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 16,
                    children: [
                      ExpressiveIconContainer(
                        size: 96,
                        shape: ExpressiveShape.cookie9Sided,
                        backgroundColor: colors.tertiaryContainer,
                        child: Icon(
                          Icons.donut_large_rounded,
                          size: 44,
                          color: colors.onTertiaryContainer,
                        ),
                      ),
                      Text(
                        'Add a habit to start tracking consistency.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              );
            }
            _syncCaches(histories, start, end, today);
            final first = _cachedFirst!;
            final stats = _cachedStats!;
            final sunday = week.add(const Duration(days: 6));
            final counts = _cachedWeekCounts!;
            final totalWeek = counts.reduce((a, b) => a + b);
            final peak = math.max(1, counts.reduce(math.max));
            final periodLabel = yearly
                ? '${focus.year}'
                : dates.formatMonthYear(focus);
            final activeHabitCount = habit == null
                ? histories.where((h) => !h.firstDay.isAfter(end)).length
                : null;
            final weekTarget = habit == null
                ? null
                : histories.single.options.weeklyGoal ??
                      List.generate(
                        7,
                        (i) => week.add(Duration(days: i)),
                      ).where(histories.single.options.scheduled).length;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  primary: widget.embedded ? false : null,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                  children: [
                    if (habit != null) ...[
                      _HabitHeroHeader(
                        title: habit.title,
                        history: histories.single,
                        day: habit.day,
                      ),
                      const SizedBox(height: 16),
                      _HabitSummary(
                        histories.single,
                        habit.day,
                        today,
                        lifetime: _cachedLifetime!,
                        streak: _cachedStreak!,
                        bestStreak: _cachedBestStreak!,
                      ),
                      const SizedBox(height: 16),
                      WeeklyCalendar(
                        history: histories.single,
                        today: today,
                        initialDay: habit.day,
                      ),
                      const SizedBox(height: 20),
                    ],
                    Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MEButtonGroup(
                          style: MEButtonGroupStyle.connected,
                          height: 44,
                          selectedIndices: {yearly ? 1 : 0},
                          onSelectionChanged: (indices) {
                            final nextYearly = indices.single == 1;
                            if (nextYearly == yearly) return;
                            AppHaptics.select();
                            setState(() => yearly = nextYearly);
                          },
                          items: const [
                            MEButtonGroupItem(child: Text('Monthly')),
                            MEButtonGroupItem(child: Text('Yearly')),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _PeriodPill(
                      periodLabel,
                      previous: start.isAfter(first) ? () => move(-1) : null,
                      next: end.isBefore(today) ? () => move(1) : null,
                    ),
                    const SizedBox(height: 16),
                    _Panel(
                      color: habit == null
                          ? colors.surfaceContainerLow
                          : colors.surfaceContainer,
                      children: [
                        if (habit == null) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Consistency',
                                  style: METypography.emphasize(
                                    theme.textTheme.titleLarge!,
                                  ),
                                ),
                              ),
                              _TagPill(
                                yearly ? 'This year' : 'This month',
                                color: colors.secondaryContainer,
                                ink: colors.onSecondaryContainer,
                              ),
                            ],
                          ),
                          ConsistencyDonut(
                            stats: stats,
                            habitCount: activeHabitCount,
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 2,
                                  children: [
                                    Text(
                                      periodLabel,
                                      style: METypography.emphasize(
                                        theme.textTheme.titleLarge!,
                                      ),
                                    ),
                                    Text(
                                      '${stats.completed} completed · ${stats.missed} missed',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              _TagPill(
                                stats.total == 0
                                    ? '—'
                                    : '${(stats.score * 100).round()}%',
                                color: colors.primaryContainer,
                                ink: colors.onPrimaryContainer,
                              ),
                            ],
                          ),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: LinearProgressIndicator(
                              value: stats.score,
                              minHeight: 14,
                              backgroundColor: colors.surfaceContainerHighest,
                            ),
                          ),
                        ],
                        Text(
                          histories.isEmpty
                              ? 'Add a habit to start tracking consistency.'
                              : stats.total == 0
                              ? 'No goals due in this period.'
                              : 'Protected days are excluded. Weekly goals count up to their target.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _Panel(
                      color: colors.surfaceContainerLow,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Habit heatmap',
                                style: METypography.emphasize(
                                  theme.textTheme.titleLarge!,
                                ),
                              ),
                            ),
                            _TagPill(
                              yearly ? '12 months' : 'Daily',
                              color: colors.tertiaryContainer,
                              ink: colors.onTertiaryContainer,
                            ),
                          ],
                        ),
                        RepaintBoundary(
                          child: _Heatmap(stats, focus, today, yearly, (date) {
                            AppHaptics.select();
                            setState(() {
                              focus = date;
                              yearly = false;
                              week = mondayOf(date);
                            });
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _Panel(
                      color: colors.surfaceContainerLow,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Weekly breakdown',
                                style: METypography.emphasize(
                                  theme.textTheme.titleLarge!,
                                ),
                              ),
                            ),
                            _TagPill(
                              habit == null
                                  ? '$totalWeek total'
                                  : '$totalWeek / $weekTarget',
                              color: colors.primaryContainer,
                              ink: colors.onPrimaryContainer,
                            ),
                          ],
                        ),
                        _PeriodPill(
                          '${dates.formatShortMonthDay(week)} – ${dates.formatShortMonthDay(sunday)}',
                          compact: true,
                          previous: week.isAfter(first)
                              ? () => shiftWeek(-7)
                              : null,
                          next: sunday.isBefore(today)
                              ? () => shiftWeek(7)
                              : null,
                        ),
                        Text(
                          habit == null
                              ? '$totalWeek completions'
                              : '$totalWeek / $weekTarget this week',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        RepaintBoundary(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            spacing: 6,
                            children: List.generate(7, (i) {
                              final date = week.add(Duration(days: i));
                              final future = date.isAfter(today);
                              final value = counts[i];
                              final isPeak = value > 0 && value == peak;
                              return Expanded(
                                child: Column(
                                  spacing: 6,
                                  children: [
                                    Text(
                                      future ? '–' : '$value',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontWeight: isPeak
                                                ? FontWeight.w800
                                                : FontWeight.w500,
                                            color: isPeak
                                                ? colors.primary
                                                : colors.onSurfaceVariant,
                                          ),
                                    ),
                                    Container(
                                      height: 12 + 88 * value / peak,
                                      decoration: BoxDecoration(
                                        color: value == 0
                                            ? colors.surfaceContainerHighest
                                            : isPeak
                                            ? colors.primary
                                            : colors.primaryContainer,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    Text(
                                      dates.narrowWeekdays[date.weekday % 7],
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            fontWeight: date == today
                                                ? FontWeight.w800
                                                : FontWeight.w500,
                                            color: date == today
                                                ? colors.primary
                                                : colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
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

class _HabitHeroHeader extends StatelessWidget {
  const _HabitHeroHeader({
    required this.title,
    required this.history,
    required this.day,
  });

  final String title;
  final HabitHistory history;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExpressiveIconContainer(
          size: 56,
          shape: ExpressiveShape.cookie9Sided,
          backgroundColor: colors.primaryContainer,
          child: Icon(
            Icons.auto_graph_rounded,
            size: 26,
            color: colors.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                title,
                style: METypography.emphasize(
                  theme.textTheme.headlineMedium!,
                ).copyWith(letterSpacing: -0.8, height: 1.05),
              ),
              if (history.options.description.isNotEmpty)
                Text(
                  history.options.description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 2),
              _TagPill(
                dates.formatFullDate(day),
                color: colors.surfaceContainerHigh,
                ink: colors.onSurfaceVariant,
                icon: Icons.calendar_today_rounded,
              ),
            ],
          ),
        ),
      ],
    );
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
    final colors = theme.colorScheme;
    final unit = history.options.weeklyGoal == null ? 'day' : 'week';
    final monday = mondayOf(day);
    final scheduled = List.generate(
      7,
      (i) => monday.add(Duration(days: i)),
    ).where(history.options.scheduled);
    final count = scheduled.where(history.completed.contains).length;
    String length(int n) => '$n $unit${n == 1 ? "" : "s"}';

    Widget metric({
      required IconData icon,
      required String label,
      required String value,
      required Color bg,
      required Color fg,
      required double radius,
    }) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: fg.withValues(alpha: .82),
                  ),
                ),
                Text(
                  value,
                  style: METypography.emphasize(
                    theme.textTheme.titleSmall!,
                  ).copyWith(color: fg),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return _Panel(
      color: colors.surfaceContainerLow,
      children: [
        ConsistencyDonut(
          stats: lifetime,
          summary: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              metric(
                icon: Icons.local_fire_department_rounded,
                label: 'Current streak',
                value: length(streak),
                bg: colors.primaryContainer,
                fg: colors.onPrimaryContainer,
                radius: MECorners.largeIncreased,
              ),
              metric(
                icon: Icons.emoji_events_outlined,
                label: 'Best streak',
                value: length(bestStreak),
                bg: colors.tertiaryContainer,
                fg: colors.onTertiaryContainer,
                radius: MECorners.medium,
              ),
              metric(
                icon: Icons.flag_outlined,
                label: 'Started',
                value: dates.formatMediumDate(history.firstDay),
                bg: colors.surfaceContainerHighest,
                fg: colors.onSurface,
                radius: MECorners.medium,
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _TagPill(
              'All time · ${lifetime.completed} completed · ${lifetime.missed} missed',
              color: colors.surfaceContainerHigh,
              ink: colors.onSurfaceVariant,
            ),
            _TagPill(
              'Week of ${dates.formatShortMonthDay(monday)} · $count / ${history.options.weeklyGoal ?? scheduled.length}',
              color: colors.secondaryContainer,
              ink: colors.onSecondaryContainer,
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(MECorners.large),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Total completions',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              Text(
                '${history.completed.length}',
                style: METypography.emphasize(
                  theme.textTheme.titleLarge!,
                ).copyWith(color: colors.primary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill(
    this.label, {
    required this.color,
    required this.ink,
    this.icon,
  });

  final String label;
  final Color color, ink;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        if (icon != null) Icon(icon, size: 12, color: ink),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children, this.color});
  final List<Widget> children;
  final Color? color;

  @override
  Widget build(BuildContext context) => Card.filled(
    margin: EdgeInsets.zero,
    color: color ?? Theme.of(context).colorScheme.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(MECorners.extraLarge),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: children,
      ),
    ),
  );
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill(
    this.title, {
    required this.previous,
    required this.next,
    this.compact = false,
  });

  final String title;
  final VoidCallback? previous, next;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: compact ? 4 : 6),
      decoration: ShapeDecoration(
        color: compact
            ? colors.surfaceContainerHigh
            : colors.surfaceContainerLow,
        shape: const StadiumBorder(),
      ),
      child: Row(
        children: [
          MEIconButton(
            tooltip: 'Previous period',
            size: MEButtonSize.extraSmall,
            width: MEIconButtonWidth.narrow,
            onPressed: previous,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: compact
                  ? theme.textTheme.labelLarge
                  : METypography.emphasize(theme.textTheme.titleMedium!),
            ),
          ),
          MEIconButton(
            tooltip: 'Next period',
            size: MEButtonSize.extraSmall,
            width: MEIconButtonWidth.narrow,
            onPressed: next,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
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
    final emptyInk =
        ThemeData.estimateBrightnessForColor(colors.surfaceContainerHighest) ==
            Brightness.dark
        ? Colors.white
        : Colors.black;
    final lowInk =
        ThemeData.estimateBrightnessForColor(colors.primaryContainer) ==
            Brightness.dark
        ? Colors.white
        : Colors.black;
    final highInk =
        ThemeData.estimateBrightnessForColor(colors.primary) == Brightness.dark
        ? Colors.white
        : Colors.black;

    Color shade(int n) => n == 0
        ? colors.surfaceContainerHighest
        : Color.lerp(colors.primaryContainer, colors.primary, n / peak)!;

    Color inkFor(int n) => n == 0
        ? emptyInk
        : (n / peak) >= 0.55
        ? highInk
        : lowInk;

    Widget yearMonth(int m) {
      final start = DateTime.utc(focus.year, m);
      final length = DateTime.utc(focus.year, m + 1, 0).day;
      final offset = start.weekday - 1;
      final isCurrent = focus.year == today.year && m == today.month;
      return Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          borderRadius: BorderRadius.circular(MECorners.large),
          border: isCurrent
              ? Border.all(color: colors.primary.withValues(alpha: .5))
              : null,
        ),
        child: Column(
          spacing: 4,
          children: [
            FittedBox(
              child: Text(
                dates
                    .formatMonthYear(start)
                    .replaceFirst('${start.year}', '')
                    .trim(),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                  color: isCurrent ? colors.primary : colors.onSurface,
                ),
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
        ),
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
                child: Center(
                  child: Text(
                    dates.narrowWeekdays[(i + 1) % 7],
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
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
                final color = future ? colors.surfaceContainer : shade(count);
                final box = AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(count > 0 ? 16 : 10),
                      border: date == today
                          ? Border.all(color: colors.onSurface, width: 2)
                          : null,
                    ),
                    child: Text(
                      '$day',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: count > 0 || date == today
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: future ? colors.outline : inkFor(count),
                      ),
                    ),
                  ),
                );
                if (future) return Expanded(child: box);
                return Expanded(
                  child: Tooltip(
                    message: '${dates.formatFullDate(date)} · $count completed',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(count > 0 ? 16 : 10),
                      onTap: () => select(date),
                      child: box,
                    ),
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
                runSpacing: 8,
                children: List.generate(12, (i) {
                  final date = DateTime.utc(focus.year, i + 1);
                  return SizedBox(
                    width: (limits.maxWidth - 8 * (columns - 1)) / columns,
                    child: Semantics(
                      label: dates.formatMonthYear(date),
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(MECorners.large),
                        onTap: date.isAfter(today) ? null : () => select(date),
                        child: yearMonth(i + 1),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: ShapeDecoration(
            color: colors.surfaceContainerHigh,
            shape: const StadiumBorder(),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              Text('0', style: theme.textTheme.labelSmall),
              for (var n = 0; n <= math.min(peak, 4); n++)
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: shade((n * peak / math.min(peak, 4)).round()),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              Text('$peak completed', style: theme.textTheme.labelSmall),
            ],
          ),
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
    const radius = Radius.circular(3);
    final cell = (size.width - gap * 6) / 7;
    final fill = Paint();
    final border = Paint()
      ..color = todayBorderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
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
            RRect.fromRectAndRadius(rect.deflate(0.9), radius),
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
