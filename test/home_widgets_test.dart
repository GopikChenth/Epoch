import 'dart:io';
import 'package:epoch/platform/home_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Widget calendar keeps UTC date keys across the year boundary', () {
    expect(
      HomeWidgets.calendarLevels({
        DateTime.utc(2026, 12, 30): 0,
        DateTime.utc(2026, 12, 31): 2,
        DateTime.utc(2027, 1, 1): 9,
      }),
      {'1798675200': 2, '1798761600': 4},
    );
  });

  test('Each Android widget has exactly two fixed launcher layouts', () {
    final root = Directory('android/app/src/main');
    final manifest = File(
      '${root.path}/AndroidManifest.xml',
    ).readAsStringSync();
    for (final feature in ['habits', 'tasks', 'github', 'gym']) {
      for (final size in ['short', 'square']) {
        final name = 'epoch_${feature}_$size';
        expect(manifest, contains('@xml/$name'));
        final xml = File('${root.path}/res/xml/$name.xml').readAsStringSync();
        expect(xml, contains('android:targetCellWidth="2"'));
        expect(xml, contains('android:minWidth="80dp"'));
        expect(
          xml,
          contains('android:minHeight="${size == 'short' ? 24 : 80}dp"'),
        );
        expect(
          xml,
          contains('android:targetCellHeight="${size == 'short' ? 1 : 2}"'),
        );
        expect(xml, contains('android:resizeMode="none"'));
        expect(File('${root.path}/res/layout/$name.xml').existsSync(), isTrue);
      }
    }
  });
}
