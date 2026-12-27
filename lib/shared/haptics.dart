import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class AppHaptics {
  static void select() => _send(HapticFeedback.selectionClick);
  static void confirm() => _send(HapticFeedback.lightImpact);
  static void remove() => _send(HapticFeedback.mediumImpact);

  static Future<void> _send(Future<void> Function() effect) async {
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      await effect();
    } on PlatformException {
      // A missing actuator must never interrupt a planner action.
    } on MissingPluginException {
      // No platform feedback available.
    }
  }
}
