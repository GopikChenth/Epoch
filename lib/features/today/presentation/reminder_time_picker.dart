import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../shared/spacing.dart';
import '../../../shared/haptics.dart';

Future<TimeOfDay?> showReminderTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) => showModalBottomSheet<TimeOfDay>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 480),
  builder: (_) => _TimeSheet(initialTime),
);

class _TimeSheet extends StatefulWidget {
  const _TimeSheet(this.initial);
  final TimeOfDay initial;
  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

String _digits(int n) => n.toString().padLeft(2, '0');

class _TimeSheetState extends State<_TimeSheet> {
  late int hour = widget.initial.hourOfPeriod;
  late int minute = widget.initial.minute;
  late bool pm = widget.initial.period == DayPeriod.pm;
  bool typing = false;
  final hours = TextEditingController();
  final minutes = TextEditingController();
  @override
  void dispose() {
    hours.dispose();
    minutes.dispose();
    super.dispose();
  }

  bool get valid =>
      !typing ||
      ((int.tryParse(hours.text) ?? 0) >= 1 &&
          (int.tryParse(hours.text) ?? 0) <= 12 &&
          (int.tryParse(minutes.text) ?? 60) < 60);

  void switchMode() {
    AppHaptics.select();
    if (!typing) {
      hours.text = _digits(hour == 0 ? 12 : hour);
      minutes.text = _digits(minute);
      hours.selection = TextSelection(baseOffset: 0, extentOffset: 2);
    } else {
      FocusScope.of(context).unfocus();
    }
    setState(() => typing = !typing);
  }

  Widget field(bool isHour) {
    final label = isHour ? 'Hour' : 'Minute';
    final theme = Theme.of(context);
    return Expanded(
      child: Material(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: typing
            ? TextField(
                controller: isHour ? hours : minutes,
                autofocus: isHour,
                keyboardType: TextInputType.number,
                textInputAction: isHour
                    ? TextInputAction.next
                    : TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge,
                decoration: InputDecoration(
                  labelText: label,
                  filled: false,
                  border: InputBorder.none,
                ),
                onTap: () {
                  final c = isHour ? hours : minutes;
                  c.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: c.text.length,
                  );
                },
                onChanged: (value) => setState(() {
                  final n = int.tryParse(value);
                  if (n == null) return;
                  if (isHour && n >= 1 && n <= 12) hour = n % 12;
                  if (!isHour && n < 60) minute = n;
                }),
              )
            : _TimeWheel(
                key: ValueKey(label),
                isHour: isHour,
                value: isHour ? hour : minute,
                onChange: (n) => setState(() {
                  if (isHour) {
                    hour = n;
                  } else {
                    minute = n;
                  }
                }),
              ),
      ),
    );
  }

  Widget period(bool afternoon) {
    final selected = pm == afternoon;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size.square(48),
          padding: EdgeInsets.zero,
          backgroundColor: selected
              ? colors.primaryContainer
              : colors.surfaceContainerLowest,
          foregroundColor: selected
              ? colors.onPrimaryContainer
              : colors.onSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(selected ? 12 : 24),
          ),
        ),
        onPressed: () {
          if (pm == afternoon) return;
          AppHaptics.select();
          setState(() => pm = afternoon);
        },
        child: Text(afternoon ? 'PM' : 'AM'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Spacing.section,
        children: [
          Row(
            textDirection: TextDirection.ltr,
            children: [
              field(true),
              SizedBox(
                width: 20,
                child: Center(
                  child: Text(
                    ':',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ),
              ),
              field(false),
              const SizedBox(width: 8),
              Column(
                spacing: 4,
                children: [
                  period(false),
                  period(true),
                  IconButton(
                    tooltip: typing ? 'Use wheels' : 'Use keyboard',
                    onPressed: switchMode,
                    icon: Icon(
                      typing
                          ? Icons.swap_vert_rounded
                          : Icons.keyboard_outlined,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (!valid)
            Text(
              'Use 01–12 for hours and 00–59 for minutes.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: valid
                    ? () {
                        AppHaptics.confirm();
                        Navigator.pop(
                          context,
                          TimeOfDay(hour: hour + (pm ? 12 : 0), minute: minute),
                        );
                      }
                    : null,
                child: const Text('Set time'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _TimeWheel extends StatefulWidget {
  const _TimeWheel({
    super.key,
    required this.isHour,
    required this.value,
    required this.onChange,
  });
  final bool isHour;
  final int value;
  final ValueChanged<int> onChange;
  @override
  State<_TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<_TimeWheel> {
  final tick = Stopwatch();
  late final controller = FixedExtentScrollController(
    initialItem: 6000 + widget.value,
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 152,
      child: Semantics(
        label: widget.isHour ? 'Hour' : 'Minute',
        child: ListWheelScrollView.useDelegate(
          controller: controller,
          physics: const FixedExtentScrollPhysics(),
          itemExtent: 60,
          diameterRatio: 2.8,
          onSelectedItemChanged: (value) {
            if (!tick.isRunning || tick.elapsedMilliseconds >= 45) {
              AppHaptics.select();
              tick
                ..reset()
                ..start();
            }
            widget.onChange(value);
          },
          childDelegate: ListWheelChildLoopingListDelegate(
            children: List.generate(widget.isHour ? 12 : 60, (i) {
              final selected = i == widget.value;
              return Center(
                child: FittedBox(
                  child: Text(
                    _digits(widget.isHour && i == 0 ? 12 : i),
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontSize: selected ? 50 : 40,
                      height: 1.1,
                      fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                      color: selected
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant.withValues(
                              alpha: .75,
                            ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
