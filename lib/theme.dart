import 'package:flutter/material.dart';

import 'models/task.dart';

/// One colour means one thing: hue is reserved for priority. Everything else
/// is neutral, so priority is the only thing that ever catches the eye.
class Palette {
  const Palette({
    required this.bg,
    required this.card,
    required this.fill,
    required this.hairline,
    required this.content,
    required this.secondary,
    required this.immediate,
    required this.high,
    required this.medium,
    required this.low,
  });

  final Color bg, card, fill, hairline, content, secondary;
  final Color immediate, high, medium, low;

  static const light = Palette(
    bg: Color(0xFFF6F7F9),
    card: Color(0xFFFFFFFF),
    fill: Color(0xFFE9EBEF),
    hairline: Color(0xFFE3E5EA),
    content: Color(0xFF15171C),
    secondary: Color(0xFF5F6673), // 5.4:1 on bg
    immediate: Color(0xFFD92D20), // 4.8:1 on white
    high: Color(0xFFB85C00), // 4.6:1
    medium: Color(0xFF2A62F0), // 5.1:1
    low: Color(0xFF8A919E), // 3.2:1 (graphic only)
  );

  static const dark = Palette(
    bg: Color(0xFF0F1114),
    card: Color(0xFF181B20),
    fill: Color(0xFF22262C),
    hairline: Color(0xFF292D34),
    content: Color(0xFFECEEF2),
    secondary: Color(0xFF9AA1AD), // 7.2:1 on bg
    immediate: Color(0xFFFF6B5E),
    high: Color(0xFFFFA24D),
    medium: Color(0xFF7FA6FF),
    low: Color(0xFF7A8190),
  );

  static Palette of(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark ? dark : light;

  Color forPriority(TaskPriority p) => switch (p) {
        TaskPriority.immediate => immediate,
        TaskPriority.high => high,
        TaskPriority.medium => medium,
        TaskPriority.low => low,
      };
}

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? Palette.dark : Palette.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    scaffoldBackgroundColor: p.bg,
    colorScheme:
        ColorScheme.fromSeed(seedColor: p.content, brightness: b).copyWith(
      surface: p.bg,
      primary: p.content,
      onPrimary: p.bg,
    ),
    dividerColor: p.hairline,
    splashFactory: InkRipple.splashFactory,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.content,
      contentTextStyle: TextStyle(color: p.bg, fontSize: 15),
      actionTextColor: p.bg,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      showDragHandle: true,
      dragHandleColor: p.hairline,
    ),
  );
  return base.copyWith(
    textTheme:
        base.textTheme.apply(bodyColor: p.content, displayColor: p.content),
  );
}
