import 'package:expressive_ui_kit/expressive_ui_kit.dart' show METheme;
import 'package:flutter/material.dart';
import '../domain/plan.dart';
import '../../habits/domain/habit_history.dart';
import '../../../platform/reminders.dart';
import '../../../shared/spacing.dart';
import '../../../shared/haptics.dart';
import 'reminder_time_picker.dart';

import '../../../shared/time/day.dart';

typedef ItemDraft = ({
  String title,
  int? timeMinutes,
  HabitOptions options,
  Map<DateTime, Recovery?> recovery,
});

Future<void> openItemEditor(
  BuildContext context, {
  required Planner planner,
  required Kind kind,
  required DateTime day,
  Item? item,
}) async {
  final draft = await showDialog<ItemDraft>(
    context: context,
    builder: (_) => ItemEditor(kind: kind, day: day, item: item),
  );
  if (!context.mounted || draft == null) return;
  await saveItemDraft(
    context,
    planner: planner,
    kind: kind,
    day: day,
    draft: draft,
    item: item,
  );
}

Future<void> saveItemDraft(
  BuildContext context, {
  required Planner planner,
  required Kind kind,
  required DateTime day,
  required ItemDraft draft,
  Item? item,
}) async {
  try {
    await planner.save(
      kind,
      day,
      draft.title,
      id: item?.id,
      timeMinutes: draft.timeMinutes,
      options: draft.options,
      recovery: draft.recovery,
    );
    AppHaptics.confirm();
    if (context.mounted &&
        kind == Kind.habit &&
        !draft.options.scheduled(day)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Habit saved for the selected weekdays.')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save changes. Please try again.'),
        ),
      );
    }
  }
}

class _Weekdays extends StatefulWidget {
  const _Weekdays(this.days, this.onToggle);
  final int days;
  final ValueChanged<int> onToggle;

  @override
  State<_Weekdays> createState() => _WeekdaysState();
}

class _WeekdaysState extends State<_Weekdays>
    with SingleTickerProviderStateMixin {
  static const labels = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  late final controller = AnimationController(vsync: this);
  int active = -1;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final spring = METheme.of(context).motion.fastSpatial;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = controller.value;
        final pulse = reduce
            ? 0.0
            : t < .16
            ? Curves.easeOutCubic.transform(t / .16)
            : 1 - spring.curve.transform((t - .16) / .84);
        return Row(
          spacing: 2,
          children: List.generate(labels.length, (index) {
            final label = labels[index];
            final bit = 1 << index;
            final selected = widget.days & bit != 0;
            final joinsStart = selected && widget.days & (bit >> 1) != 0;
            final joinsEnd = selected && widget.days & (bit << 1) != 0;
            const cap = Radius.circular(24);
            final shape = !selected
                ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
                : !joinsStart && !joinsEnd
                ? const CircleBorder()
                : RoundedRectangleBorder(
                    borderRadius: BorderRadiusDirectional.horizontal(
                      start: joinsStart ? Radius.zero : cap,
                      end: joinsEnd ? Radius.zero : cap,
                    ).resolve(Directionality.of(context)),
                  );
            final distance = (index - active).abs();
            final weight = distance == 0
                ? 24
                : distance == 1
                ? -12
                : 0;
            return Expanded(
              flex: (100 + weight * pulse).round(),
              child: Transform.translate(
                offset: Offset(0, distance == 0 ? -4 * pulse : 0),
                child: Tooltip(
                  message: label,
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: joinsStart || index == 0 ? 0 : 1,
                      end: joinsEnd || index == labels.length - 1 ? 0 : 1,
                    ),
                    child: Semantics(
                      selected: selected,
                      label: label,
                      child: TextButton(
                        onPressed: () {
                          AppHaptics.select();
                          if (!reduce) {
                            active = index;
                            controller.duration = spring.approximateDuration;
                            controller.forward(from: 0);
                          }
                          widget.onToggle(bit);
                        },
                        style: TextButton.styleFrom(
                          animationDuration: reduce
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          shape: shape,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 36),
                          backgroundColor: selected
                              ? colors.primary
                              : colors.surfaceContainerHighest,
                          foregroundColor: selected
                              ? colors.onPrimary
                              : colors.onSurfaceVariant,
                        ),
                        child: Text(label[0]),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class ItemEditor extends StatefulWidget {
  const ItemEditor({
    super.key,
    required this.kind,
    required this.day,
    this.item,
    this.onSubmit,
    this.onCancel,
  });
  final Kind kind;
  final DateTime day;
  final Item? item;
  final ValueChanged<ItemDraft>? onSubmit;
  final VoidCallback? onCancel;
  @override
  State<ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<ItemEditor> {
  late final initial = widget.item?.history?.options ?? const HabitOptions();
  late final description = TextEditingController(text: initial.description);
  late final target = TextEditingController(text: initial.target?.toString());
  late final unit = TextEditingController(text: initial.unit);
  late int days = initial.weekdays;
  late int? weekly = initial.weeklyGoal;
  final changes = <DateTime, Recovery?>{};
  late DateTime recoveryDay = widget.day.isAfter(calendarDay(DateTime.now()))
      ? calendarDay(DateTime.now())
      : widget.day;

  Widget recoveryEditor(HabitHistory history) {
    final value = changes.containsKey(recoveryDay)
        ? changes[recoveryDay]
        : history.recovery[recoveryDay];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text('Streak recovery', style: Theme.of(context).textTheme.labelLarge),
        TextButton.icon(
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(
            MaterialLocalizations.of(context).formatMediumDate(recoveryDay),
          ),
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: recoveryDay,
              firstDate: history.firstDay,
              lastDate: DateTime.now(),
            );
            if (mounted && picked != null) {
              setState(() => recoveryDay = calendarDay(picked));
            }
          },
        ),
        if (history.completed.contains(recoveryDay))
          const Text('Already completed. Choose another date.')
        else ...[
          Wrap(
            spacing: 8,
            children: [
              for (final reason in Recovery.values)
                ChoiceChip(
                  label: Text(switch (reason) {
                    Recovery.rest => 'Rest',
                    Recovery.skip => 'Skip',
                    Recovery.freeze => 'Freeze',
                  }),
                  selected: value == reason,
                  onSelected: (on) {
                    AppHaptics.select();
                    setState(() => changes[recoveryDay] = on ? reason : null);
                  },
                ),
            ],
          ),
          const Text(
            'Protect a missed day without adding a completion. Tap again to clear.',
          ),
        ],
      ],
    );
  }

  late bool measurable = initial.target != null;
  late bool reminder = initial.reminder || widget.item?.reminderMinutes != null;
  bool get expired {
    if (widget.kind != Kind.task || !reminder || minutes == null) return false;
    final d = widget.day;
    return !DateTime(
      d.year,
      d.month,
      d.day,
      time.hour,
      time.minute,
    ).isAfter(DateTime.now());
  }

  String? permissionError;
  double? get goal => double.tryParse(target.text.trim().replaceAll(',', '.'));
  bool get valid =>
      input.text.trim().isNotEmpty &&
      (weekly != null || days != 0) &&
      (!measurable || (goal?.isFinite == true && goal! > 0)) &&
      !expired &&
      (!reminder || minutes != null);

  Future<void> setReminder(bool value) async {
    AppHaptics.select();
    if (!value) {
      setState(() => reminder = false);
      return;
    }
    if (minutes == null) await pickTime();
    if (!mounted || minutes == null) return;
    final allowed = await Reminders.request();
    if (!mounted) return;
    setState(() {
      reminder = allowed;
      permissionError = allowed
          ? null
          : 'Enable notifications for Epoch in Android settings.';
    });
  }

  late final input = TextEditingController(text: widget.item?.title);
  late int? minutes =
      widget.item?.history?.timeMinutes ?? widget.item?.reminderMinutes;
  TimeOfDay get time => TimeOfDay(hour: minutes! ~/ 60, minute: minutes! % 60);

  Future<void> pickTime() async {
    final picked = await showReminderTimePicker(
      context: context,
      initialTime: minutes == null ? TimeOfDay.now() : time,
    );
    if (mounted && picked != null) {
      setState(() => minutes = picked.hour * 60 + picked.minute);
    }
  }

  @override
  void dispose() {
    input.dispose();
    description.dispose();
    unit.dispose();
    target.dispose();
    super.dispose();
  }

  void submit() {
    if (valid) {
      final draft = (
        recovery: changes,
        title: input.text.trim(),
        timeMinutes: minutes,
        options: HabitOptions(
          description: description.text.trim(),
          weekdays: days == 0 ? 127 : days,
          weeklyGoal: weekly,
          target: measurable ? goal : null,
          unit: measurable ? unit.text.trim() : '',
          reminder: reminder,
        ),
      );
      if (widget.onSubmit case final onSubmit?) {
        onSubmit(draft);
      } else {
        Navigator.pop(context, draft);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final habit = widget.kind == Kind.habit;
    final colors = Theme.of(context).colorScheme;
    final date = MaterialLocalizations.of(context).formatMediumDate(widget.day);
    return AlertDialog(
      titlePadding: Spacing.titlePadding,
      contentPadding: Spacing.contentPadding,
      actionsPadding: Spacing.actionsPadding,
      alignment: widget.onSubmit == null
          ? null
          : AlignmentDirectional.bottomEnd,
      insetPadding: widget.onSubmit == null ? null : Spacing.editorInsets,
      scrollable: true,
      title: Text(
        '${widget.item == null ? 'Add' : 'Edit'} ${widget.kind.name}',
      ),
      content: SizedBox(
        width: 350,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Spacing.section,
          children: [
            TextField(
              key: const ValueKey('title'),
              controller: input,
              autofocus: widget.onSubmit == null,
              maxLength: 80,
              onSubmitted: (_) => submit(),
              decoration: InputDecoration(
                labelText: 'Title',
                counterText: '',
                hintText: habit ? 'Read 10 pages' : 'Pick up groceries',
              ),
            ),
            if (habit) ...[
              TextField(
                controller: description,
                maxLines: 2,
                minLines: 1,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  counterText: '',
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Spacing.related,
                children: [
                  Text('Repeat', style: Theme.of(context).textTheme.labelLarge),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('Weekdays')),
                      ButtonSegment(value: true, label: Text('Weekly goal')),
                    ],
                    selected: {weekly != null},
                    onSelectionChanged: (s) {
                      AppHaptics.select();
                      setState(
                        () =>
                            weekly = s.single ? initial.weeklyGoal ?? 3 : null,
                      );
                    },
                  ),
                  if (weekly != null)
                    DropdownButton<int>(
                      isExpanded: true,
                      value: weekly,
                      items: [
                        for (int i = 1; i <= 7; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              'Any $i ${i == 1 ? "day" : "days"} per week',
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v == weekly) return;
                        AppHaptics.select();
                        setState(() => weekly = v);
                      },
                    )
                  else
                    _Weekdays(days, (bit) => setState(() => days ^= bit)),
                  if (weekly == null && days == 0)
                    Text(
                      'Choose at least one day',
                      style: TextStyle(color: colors.error),
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Spacing.related,
                children: [
                  Text(
                    'Habit type',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('Yes/No')),
                      ButtonSegment(value: true, label: Text('Measurable')),
                    ],
                    selected: {measurable},
                    onSelectionChanged: (s) {
                      AppHaptics.select();
                      setState(() => measurable = s.single);
                    },
                  ),
                ],
              ),
              if (measurable)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: Spacing.section,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: target,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Daily goal',
                              hintText: '8',
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: unit,
                            maxLength: 20,
                            decoration: const InputDecoration(
                              labelText: 'Unit',
                              hintText: 'glasses',
                              counterText: '',
                            ),
                          ),
                        ),
                      ],
                    ),
                    ListenableBuilder(
                      listenable: target,
                      builder: (_, _) {
                        if (target.text.isEmpty ||
                            (goal?.isFinite == true && goal! > 0)) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: Spacing.section),
                          child: Text(
                            'Enter a positive goal',
                            style: TextStyle(color: colors.error),
                          ),
                        );
                      },
                    ),
                  ],
                ),
            ],
            if (widget.item?.history case final history?)
              if (!history.firstDay.isAfter(calendarDay(DateTime.now())))
                recoveryEditor(history),
            if (habit || Reminders.supported) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Spacing.related,
                children: [
                  if (Reminders.supported)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(habit ? 'Reminder' : 'Set reminder'),
                      secondary: const Icon(Icons.notifications_outlined),
                      value: reminder,
                      onChanged: setReminder,
                    ),
                  if (permissionError != null)
                    Text(
                      permissionError!,
                      style: TextStyle(color: colors.error),
                    ),
                  if (permissionError != null)
                    TextButton.icon(
                      onPressed: Reminders.settings,
                      icon: const Icon(Icons.settings_outlined),
                      label: const Text('Notification settings'),
                    ),
                  if (expired)
                    Text(
                      'Choose a future time or turn off the reminder.',
                      style: TextStyle(color: colors.error),
                    ),
                  if (habit || reminder)
                    Row(
                      spacing: Spacing.related,
                      children: [
                        Expanded(
                          child: TextButton.icon(
                            onPressed: pickTime,
                            icon: const Icon(Icons.schedule),
                            label: Text(
                              minutes == null
                                  ? 'Set time'
                                  : time.format(context),
                            ),
                          ),
                        ),
                        if (minutes != null)
                          IconButton(
                            tooltip: 'Clear time',
                            onPressed: () => setState(() {
                              AppHaptics.select();
                              minutes = null;
                              reminder = false;
                            }),
                            icon: const Icon(Icons.close),
                          ),
                      ],
                    ),
                ],
              ),
            ],
            Text(
              habit
                  ? (widget.item == null
                        ? 'Starts $date'
                        : 'Changes apply to every day')
                  : 'Only on $date',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: widget.onCancel ?? () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([input, target]),
          builder: (_, _) => FilledButton(
            onPressed: valid ? submit : null,
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }
}
