import 'package:flutter/material.dart';

import 'design/theme.dart';

export 'design/tokens.dart' show LoopPalette, LoopSpace, LoopRadius, loopTapTarget;

/// Old colour names, kept for the screens that are not redesigned yet.
/// New code reads `context.loopColors` so light mode works.
class LoopColors {
  const LoopColors._();

  static const bg = Color(0xFF14172B);
  static const surface = Color(0xFF1C2036);
  static const surfaceAlt = Color(0xFF252B45);
  static const border = Color(0xFF323852);
  static const coral = Color(0xFFFF6B5E);
  static const text = Color(0xFFFAF8F5);
  static const muted = Color(0xFFAAB0C4);
  static const green = Color(0xFF6ED3A5);
  static const violet = Color(0xFF8B7CF6);
}

ThemeData buildLoopTheme() => buildLoopThemeData(Brightness.dark);
