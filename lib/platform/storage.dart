import 'dart:io';
import 'package:flutter/services.dart';

Future<File> databaseFile() async {
  final String? folder = Platform.isAndroid
      ? await const MethodChannel(
          'epoch/storage',
        ).invokeMethod<String>('directory')
      : Platform.environment['LOCALAPPDATA'];
  if (folder == null || folder.isEmpty) {
    throw StateError('Missing app data directory');
  }
  final directory = await Directory('$folder/Epoch').create(recursive: true);
  return File('${directory.path}/epoch.sqlite');
}
