import 'dart:async';
import 'package:expressive_ui_kit/expressive_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/time/day.dart';
import '../../../shared/haptics.dart';
import '../../habits/presentation/habits_screen.dart';
import '../../tasks/presentation/tasks_screen.dart';
import '../../github/presentation/github_screen.dart';
import '../../settings/settings_screen.dart';
import '../domain/plan.dart';
import 'item_editor.dart';
import 'today_view_model.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen>
    with WidgetsBindingObserver {
  static const _destinations = [
    (icon: Icons.checklist_rounded, label: 'Tasks'),
    (icon: Icons.repeat_rounded, label: 'Habits'),
    (icon: Icons.code_rounded, label: 'GitHub'),
    (icon: Icons.settings_rounded, label: 'Settings'),
  ];

  bool _collapsed = false;
  int _page = 1;
  ({Kind? kind, DateTime day})? _editor;
  final _pages = PageController(initialPage: 1);
  DateTime _today = calendarDay(DateTime.now());
  DateTime? _selected;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightTick();
  }

  void _syncToday() {
    final now = calendarDay(DateTime.now());
    if (now != _today) {
      setState(() => _today = now);
    }
  }

  void _scheduleMidnightTick() {
    _clock?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final delay =
        nextMidnight.difference(now) + const Duration(milliseconds: 50);
    _clock = Timer(delay, () {
      if (!mounted) return;
      _syncToday();
      _scheduleMidnightTick();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final db = ref.read(databaseProvider);
      db.markTablesUpdated({db.projects, db.habitLogs, db.codingLinks});
      _syncToday();
      _scheduleMidnightTick();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _selectDate(DateTime date) =>
      setState(() => _selected = date == _today ? null : date);

  int? _destination;
  void _openPage(int index) {
    _destination = index == _page ? null : index;
    if (_editor != null) _closeEditor();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _closeEditor() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _editor = null);
  }

  @override
  Widget build(BuildContext context) {
    final day = _selected ?? _today;
    final kind = switch (_page) {
      0 => Kind.task,
      1 => Kind.habit,
      _ => null,
    };
    final editor = _editor;
    final motion = METheme.of(context).motion;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final spatial = motion.defaultSpatial;
    final effects = motion.defaultEffects;
    final duration = spatial.approximateDuration;
    final colors = Theme.of(context).colorScheme;
    final desktop = switch (Theme.of(context).platform) {
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.macOS => true,
      _ => false,
    };
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return PopScope(
      canPop: editor == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _editor != null) _closeEditor();
      },
      child: Scaffold(
        floatingActionButton: _page == 3
            ? null
            : FloatingActionButton(
                tooltip: editor != null
                    ? 'Close add window'
                    : kind == null
                    ? 'Add a project'
                    : kind == Kind.task
                    ? 'Add a task'
                    : 'Add a habit',
                elevation: 0,
                hoverElevation: 0,
                focusElevation: 0,
                highlightElevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(editor == null ? 16 : 28),
                ),
                backgroundColor: editor == null
                    ? colors.primary
                    : colors.primaryContainer,
                foregroundColor: editor == null
                    ? colors.onPrimary
                    : colors.onPrimaryContainer,
                onPressed: () {
                  AppHaptics.select();
                  if (editor == null) {
                    setState(() => _editor = (kind: kind, day: day));
                  } else {
                    _closeEditor();
                  }
                },
                child: AnimatedRotation(
                  turns: editor == null ? 0 : .125,
                  duration: reducedMotion
                      ? Duration.zero
                      : motion.fastSpatial.approximateDuration,
                  curve: motion.fastSpatial.curve,
                  child: const Icon(Icons.add),
                ),
              ),
        body: _layout(
          desktop,
          wide,
          Stack(
            fit: StackFit.expand,
            children: [
              ExcludeFocus(
                excluding: editor != null,
                child: ExcludeSemantics(
                  excluding: editor != null,
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (index) {
                      if (index != _page &&
                          (_destination == null || _destination == index)) {
                        AppHaptics.select();
                      }
                      if (_destination == index) _destination = null;
                      setState(() => _page = index);
                    },
                    children: [
                      TasksScreen(
                        day: day,
                        today: _today,
                        onSelect: _selectDate,
                      ),
                      HabitsScreen(
                        day: day,
                        today: _today,
                        onSelect: _selectDate,
                      ),
                      GitHubScreen(today: _today),
                      const SettingsScreen(),
                    ],
                  ),
                ),
              ),
              if (editor != null)
                ModalBarrier(
                  color: colors.scrim.withValues(alpha: .25),
                  dismissible: true,
                  semanticsLabel: 'Close add window',
                  onDismiss: _closeEditor,
                ),
              IgnorePointer(
                ignoring: editor == null,
                child: ExcludeSemantics(
                  excluding: editor == null,
                  child: AnimatedSwitcher(
                    duration: reducedMotion ? Duration.zero : duration,
                    transitionBuilder: (child, animation) {
                      final fade = Interval(
                        0,
                        (effects.approximateDuration.inMicroseconds /
                                duration.inMicroseconds)
                            .clamp(0.0, 1.0),
                        curve: effects.curve,
                      );
                      final expansion = spatial.curve;
                      return AnimatedBuilder(
                        animation: animation,
                        child: child,
                        builder: (context, child) {
                          final closing =
                              animation.status == AnimationStatus.reverse;
                          final elapsed = closing
                              ? 1 - animation.value
                              : animation.value;
                          final scale = closing
                              ? 1 - expansion.transform(elapsed)
                              : expansion.transform(elapsed);
                          final opacity = closing
                              ? 1 - fade.transform(elapsed)
                              : fade.transform(elapsed);
                          // Anchor the editor at the center of the standard 56dp FAB.
                          const center = kFloatingActionButtonMargin + 28;
                          final rtl =
                              Directionality.of(context) == TextDirection.rtl;
                          return Opacity(
                            opacity: opacity.clamp(0.0, 1.0),
                            child: Transform.scale(
                              alignment: AlignmentDirectional.bottomEnd,
                              origin: Offset(rtl ? center : -center, -center),
                              scale: scale.clamp(0.0, double.infinity),
                              child: child,
                            ),
                          );
                        },
                      );
                    },
                    child: editor == null
                        ? null
                        : MediaQuery.removeViewInsets(
                            context: context,
                            removeBottom: true,
                            child: editor.kind == null
                                ? ProjectEditor(onClose: _closeEditor)
                                : ItemEditor(
                                    kind: editor.kind!,
                                    day: editor.day,
                                    onCancel: _closeEditor,
                                    onSubmit: (draft) async {
                                      if (_editor == null) return;
                                      final planner = ref.read(plannerProvider);
                                      _closeEditor();
                                      await saveItemDraft(
                                        context,
                                        planner: planner,
                                        kind: editor.kind!,
                                        day: editor.day,
                                        draft: draft,
                                      );
                                    },
                                  ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: desktop
            ? null
            : NavigationBar(
                selectedIndex: _page,
                onDestinationSelected: _openPage,
                destinations: [
                  for (final item in _destinations)
                    NavigationDestination(
                      icon: Icon(item.icon),
                      label: item.label,
                    ),
                ],
              ),
      ),
    );
  }

  Widget _layout(bool desktop, bool wide, Widget content) {
    if (!desktop) return content;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final expanded = wide && !_collapsed;
    return Row(
      children: [
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final count = _destinations.length + (wide ? 1 : 0);
              final compactHeight = count * 56.0 + 8;
              return AnimatedContainer(
                key: const ValueKey('desktop-sidebar'),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 240),
                curve: Curves.easeInOutCubic,
                width: expanded ? 220 : 64,
                height: expanded ? constraints.maxHeight : compactHeight,
                margin: EdgeInsets.only(left: expanded ? 0 : 8),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: expanded
                      ? colors.surfaceContainerLow
                      : colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(expanded ? 0 : 32),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: OverflowBox(
                    alignment: AlignmentDirectional.topStart,
                    minWidth: expanded ? 220 : 64,
                    maxWidth: expanded ? 220 : 64,
                    child: ListView(
                      padding: expanded
                          ? const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 16,
                            )
                          : const EdgeInsets.all(8),
                      children: [
                        if (wide)
                          Padding(
                            padding: EdgeInsets.only(bottom: expanded ? 24 : 8),
                            child: Row(
                              children: [
                                SizedBox.square(
                                  dimension: 48,
                                  child: IconButton(
                                    tooltip: expanded
                                        ? 'Collapse sidebar'
                                        : 'Expand sidebar',
                                    onPressed: () => setState(
                                      () => _collapsed = !_collapsed,
                                    ),
                                    icon: const Icon(Icons.menu_rounded),
                                  ),
                                ),
                                if (expanded) ...[
                                  const SizedBox(width: 12),
                                  Text(
                                    'Epoch',
                                    style: theme.textTheme.titleLarge,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        for (final (index, item) in _destinations.indexed)
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: index == _destinations.length - 1 ? 0 : 8,
                            ),
                            child: expanded
                                ? ListTile(
                                    selected: _page == index,
                                    selectedColor: colors.onSecondaryContainer,
                                    selectedTileColor:
                                        colors.secondaryContainer,
                                    shape: const StadiumBorder(),
                                    leading: Icon(item.icon),
                                    title: Text(item.label),
                                    onTap: () => _openPage(index),
                                  )
                                : SizedBox.square(
                                    dimension: 48,
                                    child: IconButton.filledTonal(
                                      tooltip: item.label,
                                      isSelected: _page == index,
                                      style: _page == index
                                          ? null
                                          : IconButton.styleFrom(
                                              backgroundColor:
                                                  Colors.transparent,
                                              foregroundColor:
                                                  colors.onSurfaceVariant,
                                            ),
                                      icon: Icon(item.icon),
                                      onPressed: () => _openPage(index),
                                    ),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(child: content),
      ],
    );
  }
}
