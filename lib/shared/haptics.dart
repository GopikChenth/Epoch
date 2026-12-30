import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum HapticLevel { off, soft, standard, strong }

abstract final class AppHaptics {
  static HapticLevel level = HapticLevel.standard;
  static void select() => _send(HapticFeedback.selectionClick);
  static void confirm() => _send(HapticFeedback.lightImpact);
  static void remove() => _send(HapticFeedback.mediumImpact);

  static Future<void> _send(Future<void> Function() effect) async {
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      switch (level) {
        case HapticLevel.off:
          return;
        case HapticLevel.soft:
          await HapticFeedback.selectionClick();
        case HapticLevel.standard:
          await effect();
        case HapticLevel.strong:
          await (effect == HapticFeedback.selectionClick
              ? HapticFeedback.mediumImpact()
              : HapticFeedback.heavyImpact());
      }
    } on PlatformException {
      // A missing actuator must never interrupt a planner action.
    } on MissingPluginException {
      // No platform feedback available.
    }
  }
}
