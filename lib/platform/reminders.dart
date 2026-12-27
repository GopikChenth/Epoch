import 'dart:io';
import 'package:flutter/services.dart';
import '../data/database/app_database.dart';

class Reminders {
  static Future<void> task(int id, Task? task) async {
    if (!supported) return;
    await _channel.invokeMethod<void>('update', {
      // Habit IDs are positive. Keep task alarms in a separate range.
      'id': -id,
      if (task != null && task.reminderMinutes != null) ...{
        'title': task.title,
        'minutes': task.reminderMinutes,
        'start': task.day.toUtc().millisecondsSinceEpoch,
        'once': true,
      },
    });
  }

  static const _channel = MethodChannel('epoch/reminders');
  static bool get supported => Platform.isAndroid;
  static Future<bool> request() async =>
      supported && await _channel.invokeMethod<bool>('request') == true;

  static Future<void> update(int id, Habit? habit) async {
    if (!supported) return;
    await _channel.invokeMethod<void>('update', {
      'id': id,
      if (habit != null && habit.reminder) ...{
        'title': habit.title,
        'minutes': habit.timeMinutes,
        'days': habit.weekdays,
        'start': habit.firstDay.toUtc().millisecondsSinceEpoch,
      },
    });
  }
}
