import 'package:flutter/material.dart';

bool isDesktop(BuildContext context) => switch (Theme.of(context).platform) {
  TargetPlatform.windows ||
  TargetPlatform.linux ||
  TargetPlatform.macOS => true,
  _ => false,
};

// A 220 dp sidebar leaves at least 760 dp for the planner and overview.
bool usesSidebar(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return isDesktop(context) || (size.width >= 980 && size.height >= 500);
}
