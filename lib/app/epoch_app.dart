import 'package:flutter/material.dart';
import 'package:dynamic_color/dynamic_color.dart';
import '../features/settings/preferences.dart';
import 'package:expressive_ui_kit/expressive_ui_kit.dart';
import 'package:go_router/go_router.dart';
import '../features/today/presentation/today_screen.dart';

final _router = GoRouter(
  routes: [GoRoute(path: '/', builder: (_, _) => const TodayScreen())],
);

ThemeData epochTheme(Brightness brightness, {ColorScheme? system}) {
  final scheme =
      (preferences.dynamicColors ? system : null) ??
      ColorScheme.fromSeed(
        seedColor: Color(preferences.accent),
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
      );
  final colors =
      preferences.mode == Appearance.amoled && brightness == Brightness.dark
      ? scheme.copyWith(
          surface: Colors.black,
          surfaceContainerLowest: Colors.black,
          surfaceContainerLow: const Color(0xff090909),
          surfaceContainer: const Color(0xff141414),
        )
      : scheme;
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    inputDecorationTheme: const InputDecorationTheme(filled: true),
  );
}

class EpochApp extends StatelessWidget {
  const EpochApp({super.key});
  @override
  Widget build(BuildContext context) => METheme(
    data: const METhemeData(),
    child: DynamicColorBuilder(
      builder: (light, dark) => ListenableBuilder(
        listenable: preferences.themeListenable,
        builder: (_, _) => MaterialApp.router(
          title: 'Epoch',
          debugShowCheckedModeBanner: false,
          routerConfig: _router,
          theme: epochTheme(Brightness.light, system: light),
          darkTheme: epochTheme(Brightness.dark, system: dark),
          themeMode: switch (preferences.mode) {
            Appearance.system => ThemeMode.system,
            Appearance.light => ThemeMode.light,
            _ => ThemeMode.dark,
          },
          builder: (_, child) => LockGate(child: child!),
        ),
      ),
    ),
  );
}
