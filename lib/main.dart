import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/epoch_app.dart';
import 'platform/home_widgets.dart';

import 'features/settings/preferences.dart';
import 'features/settings/scheduled_backups.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await preferences.load();
  HomeWidgets.initialize();
  startDesktopBackups();
  runApp(const ProviderScope(child: EpochApp()));
}
