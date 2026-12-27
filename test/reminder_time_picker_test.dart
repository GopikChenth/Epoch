import 'package:epoch/features/today/presentation/reminder_time_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('reminder wheels wrap and keyboard handles noon and midnight', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    TimeOfDay? result;
    final effects = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        effects.add(call.arguments as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showReminderTimePicker(
                  context: context,
                  initialTime: const TimeOfDay(hour: 11, minute: 59),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Open');
    await tap('AM');
    expect(effects, isEmpty);
    for (final wheel
        in tester
            .widgetList<ListWheelScrollView>(find.byType(ListWheelScrollView))
            .toList()) {
      final controller = wheel.controller! as FixedExtentScrollController;
      controller.jumpToItem(controller.selectedItem + 1);
      await tester.pumpAndSettle();
    }
    await tap('PM');
    expect(effects, List.filled(3, 'HapticFeedbackType.selectionClick'));
    await tap('Set time');
    expect(effects.last, 'HapticFeedbackType.lightImpact');
    expect(result, const TimeOfDay(hour: 12, minute: 0));
    await tap('Open');
    await tester.tap(find.byTooltip('Use keyboard'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '12');
    await tester.enterText(find.byType(TextField).last, '60');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField).last, '00');
    await tester.pump();
    await tap('Set time');
    expect(result, const TimeOfDay(hour: 0, minute: 0));
  });
}
