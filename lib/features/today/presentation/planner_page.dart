import 'package:flutter/material.dart';
import '../../../shared/spacing.dart';
import '../../../shared/desktop.dart';
import '../../../shared/haptics.dart';
import '../../../shared/undo.dart';
import '../../../shared/skeleton.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expressive_ui_kit/expressive_ui_kit.dart';
import '../../analytics/presentation/analytics_sheet.dart';
import '../../tasks/presentation/task_overview.dart';
import '../../gym/gym_progress.dart';
import '../domain/plan.dart';
import 'item_editor.dart';
import 'global_search.dart';
import 'today_view_model.dart';

typedef PlannerListBuilder =
    Widget Function(
      List<Item> items, {
      required void Function(Item item, [DateTime? date]) onToggle,
      required ValueChanged<Item> onEdit,
      required ValueChanged<Item> onDelete,
    });

class PlannerPage extends ConsumerStatefulWidget {
  const PlannerPage({
    super.key,
    required this.kind,
    required this.day,
    required this.today,
    this.select,
    required this.buildSliver,
    this.headerCard,
    this.showOverview = true,
  });

  final Kind kind;
  final DateTime day, today;
  final ValueChanged<DateTime>? select;
  final PlannerListBuilder buildSliver;
  final Widget? headerCard;
  final bool showOverview;

  @override
  ConsumerState<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends ConsumerState<PlannerPage> {
  DateTime get day => widget.day;
  DateTime get today => widget.today;
  void select(DateTime date) => widget.select?.call(date);

  Future<void> write(
    Future<void> Function(Planner) operation, {
    bool deleting = false,
  }) async {
    try {
      await operation(ref.read(plannerProvider));
      if (deleting) {
        AppHaptics.remove();
      } else {
        AppHaptics.confirm();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save changes. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> edit(Item item) => openItemEditor(
    context,
    planner: ref.read(plannerProvider),
    kind: item.kind,
    day: day,
    item: item,
  );

  Future<void> toggle(Item item, [DateTime? selected]) async {
    final date = selected ?? (item.kind == Kind.habit ? today : day);
    if (item.kind == Kind.habit && date.isAfter(today)) return;
    final history = item.history;
    final goal = history?.options.target;
    if (history == null || goal == null) {
      await write((p) => p.check(item, date));
      return;
    }
    final previous =
        history.amounts[date] ??
        (history.completed.contains(date) ? goal : 0.0);
    double? amount = previous > 0 ? previous : null;
    final result = await showDialog<double>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          scrollable: true,
          title: Text(item.title),
          content: TextFormField(
            initialValue: amount?.toString(),
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Daily total',
              suffixText: history.options.unit,
              helperText: 'Goal · ${history.options.format(goal)}',
            ),
            onChanged: (s) =>
                refresh(() => amount = double.tryParse(s.replaceAll(',', '.'))),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            if (previous > 0)
              TextButton(
                onPressed: () => Navigator.pop(dialog, 0.0),
                child: const Text('Clear'),
              ),
            FilledButton(
              onPressed: amount?.isFinite == true && amount! >= 0
                  ? () => Navigator.pop(dialog, amount)
                  : null,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (mounted && result != null) {
      await write((p) => p.check(item, date, amount: result));
    }
  }

  Future<void> remove(Item item) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${item.kind.name}?'),
        content: Text(
          item.kind == Kind.habit
              ? 'This removes “${item.title}” and all its daily checkmarks.'
              : 'Remove “${item.title}” from your plan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (mounted && yes == true) {
      await write((p) async {
        final restore = await p.remove(item);
        if (mounted) offerUndo(context, 'Deleted “${item.title}”', restore);
      }, deleting: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final kind = widget.kind;
    final habit = kind == Kind.habit;
    final plan = ref.watch(
      habit ? habitsForDayProvider(day) : tasksForDayProvider(day),
    );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final items = plan.value ?? [];
    final gym = habit && widget.headerCard != null
        ? ref.watch(gymHistoryProvider(today))
        : null;
    final total = items.length + (gym?.options.scheduled(day) == true ? 1 : 0);
    final done =
        items.where((e) => e.done).length +
        (gym?.completed.contains(day) == true ? 1 : 0);
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final pagePadding = Spacing.page(wide);
    final desktop = usesSidebar(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: desktop ? 1140 : 680),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final split =
                    widget.showOverview && desktop && bounds.maxWidth >= 760;
                // Reserve space below the analytics controls for the add button.
                final overview = widget.showOverview && desktop
                    ? RepaintBoundary(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 80),
                          child: habit
                              ? HabitOverview(today, key: ValueKey(today))
                              : TaskOverview(
                                  day: day,
                                  today: today,
                                  onSelect: select,
                                ),
                        ),
                      )
                    : null;
                final planner = CustomScrollView(
                  key: PageStorageKey(kind),
                  slivers: [
                    SliverAppBar(
                      pinned: true,
                      centerTitle: false,
                      title: Text(
                        dates.formatMonthYear(day),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge,
                      ),
                      actions: [
                        const GlobalSearchButton(),
                        if (day != today)
                          TextButton(
                            onPressed: () => select(today),
                            child: const Text('Today'),
                          ),
                        if (!desktop && habit)
                          MEIconButton(
                            tooltip: 'Habit analytics',
                            icon: const Icon(Icons.donut_large_rounded),
                            onPressed: () => showAnalytics(context, today),
                            width: MEIconButtonWidth.wide,
                          )
                        else if (!desktop)
                          MEIconButton(
                            tooltip: 'Task overview',
                            icon: const Icon(Icons.calendar_month_rounded),
                            onPressed: () async {
                              AppHaptics.select();
                              final date = await showTaskOverview(
                                context,
                                day,
                                today,
                              );
                              if (mounted && date != null) select(date);
                            },
                            width: MEIconButtonWidth.wide,
                          ),
                        const SizedBox(width: 16),
                      ],
                    ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding.left,
                        pagePadding.top,
                        pagePadding.right,
                        items.isEmpty && (!desktop || split)
                            ? pagePadding.bottom
                            : 24,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!desktop && !habit) ...[
                              Text(
                                'Tasks',
                                style: theme.textTheme.displayLarge!.copyWith(
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -2,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TaskDaySummary(
                                standalone: true,
                                day: day,
                                today: today,
                                tasks: plan,
                                retry: () =>
                                    ref.invalidate(tasksForDayProvider(day)),
                                onSelect: (date) {
                                  AppHaptics.select();
                                  select(date);
                                },
                              ),
                            ] else
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          habit ? 'Habits' : 'Tasks',
                                          style: theme.textTheme.displayLarge!
                                              .copyWith(
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: -2,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          dates.formatFullDate(day),
                                          style: theme.textTheme.bodyLarge!
                                              .copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (total > 0)
                                    Semantics(
                                      label: '$done of $total complete',
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          RepaintBoundary(
                                            child: TweenAnimationBuilder<double>(
                                              duration:
                                                  MediaQuery.disableAnimationsOf(
                                                    context,
                                                  )
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 450,
                                                    ),
                                              curve: Curves.easeOutCubic,
                                              tween: Tween(end: done / total),
                                              builder: (_, value, _) => TickerMode(
                                                enabled: false,
                                                child:
                                                    MECircularProgressIndicator(
                                                      value: value,
                                                      size: 88,
                                                      waves: 8,
                                                      amplitude: 1.4,
                                                      strokeWidth: 6,
                                                    ),
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '$done/$total',
                                            style: theme.textTheme.titleLarge!
                                                .copyWith(
                                                  color: colors.primary,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            if (widget.headerCard != null) ...[
                              const SizedBox(height: 24),
                              widget.headerCard!,
                            ],
                            if (plan.isLoading && !plan.hasValue) ...[
                              const SizedBox(height: 24),
                              habit
                                  ? const HabitListSkeleton()
                                  : const TaskListSkeleton(),
                            ] else if (plan.hasError && !plan.hasValue) ...[
                              const SizedBox(height: 24),
                              TextButton(
                                onPressed: () => ref.invalidate(
                                  habit
                                      ? habitsForDayProvider(day)
                                      : tasksForDayProvider(day),
                                ),
                                child: const Text('Could not load plan. Retry'),
                              ),
                            ] else if (items.isEmpty &&
                                widget.headerCard == null) ...[
                              const SizedBox(height: 24),
                              Padding(
                                padding: EdgeInsets.only(top: wide ? 64 : 32),
                                child: Column(
                                  children: [
                                    ExpressiveIconContainer(
                                      size: 112,
                                      shape: ExpressiveShape.cookie9Sided,
                                      backgroundColor: colors.tertiaryContainer,
                                      child: Icon(
                                        Icons.event_available_rounded,
                                        size: 52,
                                        color: colors.onTertiaryContainer,
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    Text(
                                      habit
                                          ? 'No habits for this day'
                                          : 'No tasks for this day',
                                      style: theme.textTheme.headlineSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (items.isNotEmpty)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          pagePadding.left,
                          0,
                          pagePadding.right,
                          desktop && !split ? 24 : pagePadding.bottom,
                        ),
                        sliver: widget.buildSliver(
                          items,
                          onToggle: toggle,
                          onEdit: edit,
                          onDelete: remove,
                        ),
                      ),
                    if (widget.showOverview && desktop && !split)
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: bounds.maxHeight.clamp(440.0, 820.0),
                          child: overview!,
                        ),
                      ),
                  ],
                );
                return Row(
                  children: [
                    Expanded(child: RepaintBoundary(child: planner)),
                    if (split)
                      SizedBox(
                        width: (bounds.maxWidth * .40).clamp(340.0, 460.0),
                        child: overview!,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
