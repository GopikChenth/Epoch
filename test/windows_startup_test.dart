import 'package:epoch/features/settings/windows_startup_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('epoch/windows_startup');
  const app = MaterialApp(home: Scaffold(body: WindowsStartupTile()));

  testWidgets('Startup registration changes only when the user toggles it', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return call.method == 'enable';
    });
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    bool enabled() =>
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;
    expect(calls, ['get']);
    expect(enabled(), isFalse);
    await tester.tap(find.text('Run at startup'));
    await tester.pumpAndSettle();
    expect(enabled(), isTrue);
    await tester.tap(find.text('Run at startup'));
    await tester.pumpAndSettle();
    expect(enabled(), isFalse);
    expect(calls, ['get', 'enable', 'disable']);
  });

  testWidgets('Retry reads the saved registration after a Windows error', (
    tester,
  ) async {
    var reads = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      expect(call.method, 'get');
      if (++reads == 1) throw PlatformException(code: 'read');
      return true;
    });
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
  });
}
