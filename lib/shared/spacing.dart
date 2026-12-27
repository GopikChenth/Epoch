import 'package:flutter/widgets.dart';

abstract final class Spacing {
  static const double compact = 4;
  static const double related = 8;
  static const double section = 16;
  static const editorInsets = EdgeInsets.fromLTRB(16, 16, 16, 84);
  static const titlePadding = EdgeInsets.fromLTRB(16, 20, 16, 0);
  static const contentPadding = EdgeInsets.all(section);
  static const actionsPadding = EdgeInsets.fromLTRB(16, 0, 16, 16);
  static EdgeInsets page(bool wide) =>
      EdgeInsets.fromLTRB(section, wide ? 32 : 20, section, 120);
}
