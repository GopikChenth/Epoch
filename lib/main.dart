import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/epoch_app.dart';

import 'features/settings/preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await preferences.load();
  runApp(const ProviderScope(child: EpochApp()));
}
