import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/database/app_database.dart';
import '../../../shared/skeleton.dart';
import '../../../platform/home_widgets.dart';
import '../../today/presentation/today_view_model.dart';
import '../data/github_sync.dart';
import '../data/contribution_calendar.dart';
import '../domain/commit_streak.dart';

class ActivityOverview extends ConsumerStatefulWidget {
  const ActivityOverview(this.items, this.today, {super.key});
  final List<Project> items;
  final DateTime today;
  @override
  ConsumerState<ActivityOverview> createState() => _ActivityState();
}

class _ActivityState extends ConsumerState<ActivityOverview> {
  bool branches = false;
  String? _cachedLogin;
  DateTime? _cachedToday;
  ContributionCalendar? _cachedCalendar;
  List<Project>? _cachedItems;
  Map<DateTime, int>? _cachedCounts;
  CommitStreak? _cachedStreak;
  int _cachedActive30 = 0;

  bool _sameProjects(List<Project> a, List<Project> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].commitDays != b[i].commitDays || a[i].author != b[i].author) {
        return false;
      }
    }
    return true;
  }

  void _syncMetrics(
    String? login,
    DateTime today,
    ContributionCalendar? calendar,
  ) {
    final sameItems =
        login != null ||
        (_cachedItems != null && _sameProjects(_cachedItems!, widget.items));
    if (_cachedCounts != null &&
        _cachedLogin == login &&
        _cachedToday == today &&
        identical(_cachedCalendar, calendar) &&
        sameItems) {
      return;
    }
    _cachedLogin = login;
    _cachedToday = today;
    _cachedCalendar = calendar;
    if (calendar != null) {
      HomeWidgets.calendar(calendar.levels, branches: branches);
    }
    _cachedItems = login == null ? widget.items : null;
    final counts = calendar?.counts ?? <DateTime, int>{};
    if (login == null) {
      for (final p in widget.items) {
        for (final d in activityDays(p, login)) {
          counts[d] = (counts[d] ?? 0) + 1;
        }
      }
    }
    _cachedCounts = counts;
    _cachedStreak = CommitStreak(counts.keys.toSet(), today);
    var active = 0;
    for (final d in counts.keys) {
      if (!d.isAfter(today) && today.difference(d).inDays < 30) active++;
    }
    _cachedActive30 = active;
  }

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final loginState = ref.watch(loginProvider);
    if (loginState.isLoading && !loginState.hasValue) {
      return const GitHubActivitySkeleton();
    }
    final login = loginState.value;
    final provider = login == null
        ? null
        : calendarProvider((login: login, today: today, branches: branches));
    final state = provider == null ? null : ref.watch(provider);
    final cached = login != null && state != null && !state.hasValue
        ? ref.watch(cachedCalendarProvider((login: login, branches: branches)))
        : null;
    final calendar = state?.value ?? cached?.value;
    if (login != null &&
        calendar == null &&
        ((state?.isLoading ?? false) || (cached?.isLoading ?? false))) {
      return const GitHubActivitySkeleton();
    }
    _syncMetrics(login, today, calendar);
    final counts = _cachedCounts!;
    final streak = _cachedStreak!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget stat(String title, int value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: colors.primary,
            ),
          ),
          Text(title, style: theme.textTheme.labelMedium),
        ],
      ),
    );
    return Card.filled(
      margin: const EdgeInsets.only(top: 12),
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (provider != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '@$login · Activity',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh activity',
                    onPressed: state!.isLoading
                        ? null
                        : () => ref.invalidate(provider),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Profile')),
                  ButtonSegment(value: true, label: Text('All branches')),
                ],
                selected: {branches},
                onSelectionChanged: (value) =>
                    setState(() => branches = value.single),
              ),
              if (state.isLoading) ...[
                const LinearProgressIndicator(),
                if (branches) const Text('Scanning branches for your commits…'),
              ],
              if (state.hasError)
                Text(
                  state.error is FormatException
                      ? (state.error as FormatException).message
                      : 'Could not load activity. Check your connection and refresh.',
                ),
              if (calendar?.warning case final warning?) Text(warning),
            ] else
              Text('Combined activity', style: theme.textTheme.titleMedium),
            if (login == null || calendar != null) ...[
              Row(
                children: [
                  stat('Day streak', streak.current),
                  stat('Best streak', streak.best),
                  stat('Active · 30d', _cachedActive30),
                ],
              ),
              _Heatmap(
                counts,
                today,
                calendar,
                branches,
                key: ValueKey((login, branches, today)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Heatmap extends StatefulWidget {
  const _Heatmap(
    this.counts,
    this.today,
    this.calendar,
    this.branches, {
    super.key,
  });
  final ContributionCalendar? calendar;
  final bool branches;
  final Map<DateTime, int> counts;
  final DateTime today;
  @override
  State<_Heatmap> createState() => _HeatmapState();
}

class _HeatmapState extends State<_Heatmap> {
  DateTime? selected;
  late List<Color> _palette;
  Color? _lastSurface;
  Color? _lastPrimary;
  Color? _lastOnSurface;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = Theme.of(context).colorScheme;
    if (_lastSurface != c.surfaceContainer ||
        _lastPrimary != c.primary ||
        _lastOnSurface != c.onSurface) {
      _lastSurface = c.surfaceContainer;
      _lastPrimary = c.primary;
      _lastOnSurface = c.onSurface;
      _palette = [
        Color.alphaBlend(c.onSurface.withValues(alpha: .12), c.surfaceContainer),
        Color.lerp(c.surfaceContainer, c.primary, .44)!,
        Color.lerp(c.surfaceContainer, c.primary, .64)!,
        Color.lerp(c.surfaceContainer, c.primary, .82)!,
        c.primary,
      ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    final label = theme.textTheme.labelSmall?.copyWith(
      color: c.onSurfaceVariant,
    );
    final today = widget.today;
    final sunday = today.subtract(Duration(days: today.weekday % 7));
    final first = widget.calendar?.first;
    final weeks = first == null
        ? 53
        : (sunday.difference(first).inDays + 6) ~/ 7 + 1;
    String describe(int n) => widget.calendar == null
        ? '$n active ${n == 1 ? "branch" : "branches"}'
        : '$n ${widget.branches ? "commit" : "contribution"}${n == 1 ? "" : "s"}';
    final day = selected ?? today;
    final count = widget.counts[day] ?? 0;
    final palette = _palette;
    const pitch = 18.0;
    Widget square(int n, {bool current = false}) => Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: palette[widget.calendar == null && n >= 3 ? 4 : n.clamp(0, 4)],
        borderRadius: BorderRadius.circular(4),
        border: current ? Border.all(color: c.onSurface, width: 2) : null,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Row(
          children: [
            SizedBox(
              width: 32,
              child: Column(
                children: [
                  for (var i = 0; i < 8; i++)
                    SizedBox(
                      height: pitch,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          child: Text(
                            const [
                              '',
                              'Sun',
                              'Mon',
                              'Tue',
                              'Wed',
                              'Thu',
                              'Fri',
                              'Sat',
                            ][i],
                            style: label,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: RepaintBoundary(
                child: SizedBox(
                  height: pitch * 8,
                  child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  itemCount: weeks,
                  itemExtent: pitch,
                  itemBuilder: (context, index) {
                    final start = sunday.subtract(Duration(days: index * 7));
                    final month = dates
                        .formatShortMonthDay(start)
                        .split(' ')
                        .first;
                    final showMonth =
                        index == 0 ||
                        index >= 3 &&
                            start.add(const Duration(days: 7)).month !=
                                start.month;
                    return Column(
                      children: [
                        SizedBox(
                          height: pitch,
                          width: pitch,
                          child: showMonth
                              ? OverflowBox(
                                  alignment: Alignment.centerRight,
                                  minWidth: 0,
                                  maxWidth: 48,
                                  child: Text(month, style: label, maxLines: 1),
                                )
                              : null,
                        ),
                        for (var i = 0; i < 7; i++)
                          Builder(
                            builder: (context) {
                              final date = start.add(Duration(days: i));
                              if (first != null && date.isBefore(first)) {
                                return const SizedBox.square(dimension: pitch);
                              }
                              if (date.isAfter(today)) {
                                return Semantics(
                                  container: true,
                                  label:
                                      '${dates.formatFullDate(date)}, upcoming',
                                  child: SizedBox.square(
                                    dimension: pitch,
                                    child: Center(
                                      child: Container(
                                        width: 14,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: c.outlineVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }
                              final n = widget.counts[date] ?? 0;
                              return Semantics(
                                label:
                                    '${dates.formatFullDate(date)}, ${describe(n)}',
                                selected: date == day,
                                button: true,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => selected = date),
                                  child: SizedBox.square(
                                    dimension: pitch,
                                    child: Center(
                                      child: square(
                                        widget.calendar?.levels[date] ?? n,
                                        current: date == day,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            ),
          ],
        ),
        if (widget.calendar != null)
          Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                widget.branches ? 'Unique commits' : 'GitHub contributions',
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(width: 4),
              Text('Less', style: label),
              for (var i = 0; i < 5; i++) square(i),
              Text('More', style: label),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Active branches', style: theme.textTheme.labelMedium),
              for (int i = 0; i < 4; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    square(i),
                    Text(
                      i == 3 ? '3+' : '$i',
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
            ],
          ),
        Text(
          '${day == today ? "Today" : dates.formatMediumDate(day)} · ${describe(count)}',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class BranchDetails extends ConsumerWidget {
  const BranchDetails(this.project, this.today, {super.key});
  final Project project;
  final DateTime today;
  Future<void> choose(BuildContext context, WidgetRef ref, String login) async {
    final db = ref.read(databaseProvider);
    final habits = await (db.select(
      db.habits,
    )..where((h) => h.target.isNull())).get();
    if (!context.mounted) return;
    final id = await showDialog<int>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Coding habit'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'A commit by @$login on ${project.branch} completes a scheduled yes/no habit from today onward. Existing check-ins and recovery days are preserved.',
            ),
          ),
          if (habits.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Create a yes/no habit first.'),
            ),
          for (final h in habits)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, h.id),
              child: Text(h.title),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, 0),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
    if (id == null || !context.mounted) return;
    await db.transaction(() async {
      await (db.delete(db.codingLinks)..where(
            (l) =>
                l.repo.equals(project.repo) & l.branch.equals(project.branch),
          ))
          .go();
      if (id == 0) return;
      await db
          .into(db.codingLinks)
          .insert(
            CodingLinksCompanion.insert(
              repo: project.repo,
              branch: project.branch,
              habit: id,
              login: login,
              since: today,
            ),
          );
      await applyActivity(db, project, today);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(
      linksProvider.select(
        (state) => state.value
            ?.where(
              (l) => l.repo == project.repo && l.branch == project.branch,
            )
            .firstOrNull,
      ),
    );
    final name = link == null ? null : ref.watch(_habitName(link.habit)).value;
    final login =
        link?.login ?? project.author ?? ref.watch(loginProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (login == null)
          const Text(
            'Sign in or add this branch with your GitHub username to link a habit.',
          )
        else
          TextButton.icon(
            onPressed: () => choose(context, ref, login),
            icon: const Icon(Icons.link_rounded),
            label: Text(name == null ? 'Link coding habit' : 'Linked · $name'),
          ),
      ],
    );
  }
}

final _habitName = StreamProvider.autoDispose.family<String?, int>((ref, id) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.habits,
  )..where((h) => h.id.equals(id))).watchSingleOrNull().map((h) => h?.title);
});
