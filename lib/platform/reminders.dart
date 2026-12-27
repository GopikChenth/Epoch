import 'dart:io';
import 'package:flutter/services.dart';
import '../data/database/app_database.dart';

class Reminders {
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
