import 'package:flutter/material.dart';

import 'tokens.dart';

ThemeData buildLoopThemeData(Brightness brightness, {bool reduceMotion = false}) {
  final dark = brightness == Brightness.dark;
  final p = dark ? LoopPalette.dark : LoopPalette.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: p.coral,
      onPrimary: p.onCoral,
      secondary: p.navy,
      onSecondary: p.offWhite,
      error: p.danger,
      onError: p.offWhite,
      surface: p.surface,
      onSurface: p.text,
      surfaceContainerHighest: p.surfaceAlt,
      outline: p.border,
    ),
    scaffoldBackgroundColor: p.bg,
    fontFamily: LoopType.body,
  );

  TextTheme textTheme(TextTheme t) => t.copyWith(
        displayLarge: LoopType.h1.copyWith(color: p.text),
        displayMedium: LoopType.h2.copyWith(color: p.text),
        headlineMedium: LoopType.h2.copyWith(color: p.text),
        headlineSmall: LoopType.h3.copyWith(color: p.text),
        titleLarge: LoopType.h3.copyWith(color: p.text),
        titleMedium: LoopType.label.copyWith(
          color: p.text,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: LoopType.bodyText.copyWith(color: p.text, fontSize: 15),
        bodyMedium: LoopType.bodyText.copyWith(color: p.text),
        bodySmall: LoopType.caption.copyWith(color: p.textMuted),
        labelLarge: LoopType.label.copyWith(color: p.text),
        labelSmall: LoopType.caption.copyWith(
          color: p.textMuted,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      );

  return base.copyWith(
    textTheme: textTheme(base.textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: LoopType.h2.copyWith(color: p.text, fontSize: 20),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LoopRadius.lg),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: LoopType.bodyText.copyWith(color: p.textMuted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LoopRadius.md),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LoopRadius.md),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LoopRadius.md),
        borderSide: BorderSide(color: p.coral, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.coral,
        foregroundColor: p.onCoral,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LoopRadius.pill),
        ),
        textStyle: LoopType.label.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: p.onCoral,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        minimumSize: const Size(0, 48),
        side: BorderSide(color: p.border, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LoopRadius.pill),
        ),
        textStyle: LoopType.label.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.coral,
        minimumSize: const Size(loopTapTarget, loopTapTarget),
        textStyle: LoopType.label.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.coralSoft,
      side: BorderSide(color: p.border),
      labelStyle: LoopType.label.copyWith(color: p.text),
      secondaryLabelStyle: LoopType.label.copyWith(color: p.navy),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LoopRadius.pill),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.coralSoft,
      labelTextStyle: WidgetStateProperty.all(
        LoopType.caption.copyWith(fontWeight: FontWeight.w700, color: p.text),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(LoopRadius.lg)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LoopRadius.lg),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.navy,
      contentTextStyle: LoopType.bodyText.copyWith(color: p.offWhite),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LoopRadius.md),
      ),
    ),
    extensions: [
      LoopTokens(palette: p, reduceMotion: reduceMotion),
    ],
  );
}
