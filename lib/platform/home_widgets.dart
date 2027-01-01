import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database/app_database.dart';
import '../features/settings/preferences.dart';

class HomeWidgets {
  static const _channel = MethodChannel('epoch/widgets');

  static Future<void> _send(String method, [Map<String, Object?>? data]) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>(method, data);
    } on PlatformException catch (error) {
      debugPrint('Widget refresh failed: ${error.code}');
    } on MissingPluginException {
      // The background sync engine has no activity channel.
    }
  }

  static void initialize() {
    if (!Platform.isAndroid) return;
    preferences.addListener(syncSettings);
    syncSettings();
  }

  static void syncSettings() {
    int primary(Brightness brightness) => ColorScheme.fromSeed(
      seedColor: Color(preferences.accent),
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
    ).primary.toARGB32();
    unawaited(
      _send('preferences', {
        'locked': preferences.lock,
        'gym': preferences.advancedGym,
        'dynamic': preferences.widgetWallpaper,
        'light': primary(Brightness.light),
        'dark': primary(Brightness.dark),
        'mode': preferences.mode.name,
      }),
    );
  }

  static void Function() observe(AppDatabase db) {
    if (!Platform.isAndroid) return () {};
    Timer? timer;
    final sub = db.tableUpdates().listen((_) {
      timer?.cancel();
      timer = Timer(const Duration(milliseconds: 160), refresh);
    });
    return () {
      timer?.cancel();
      sub.cancel();
    };
  }

  static void refresh() => unawaited(_send('refresh'));

  static Map<String, int> calendarLevels(Map<DateTime, int> levels) => {
    for (final e in levels.entries)
      if (e.value > 0)
        (e.key.millisecondsSinceEpoch ~/ 1000).toString(): e.value.clamp(1, 4),
  };

  static void calendar(Map<DateTime, int>? levels, {bool branches = false}) {
    if (!Platform.isAndroid) return;
    unawaited(
      _send('calendar', {
        'levels': levels == null ? null : jsonEncode(calendarLevels(levels)),
        'branches': branches,
      }),
    );
  }
}
