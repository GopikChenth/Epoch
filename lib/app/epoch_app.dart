import 'package:flutter/material.dart';
import 'package:expressive_ui_kit/expressive_ui_kit.dart';
import 'package:go_router/go_router.dart';
import '../features/today/presentation/today_screen.dart';

final _router = GoRouter(
  routes: [GoRoute(path: '/', builder: (_, _) => const TodayScreen())],
);

ThemeData epochTheme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xff6750a4),
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
  );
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
    child: MaterialApp.router(
      title: 'Epoch',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: epochTheme(Brightness.light),
      darkTheme: epochTheme(Brightness.dark),
    ),
  );
}
