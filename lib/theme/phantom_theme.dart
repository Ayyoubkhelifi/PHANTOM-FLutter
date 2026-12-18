import 'package:flutter/material.dart';

abstract final class PhantomColors {
  static const bg = Color(0xFF050607);
  static const panel = Color(0xFF0A0C0E);
  static const sunken = Color(0xFF07090A);
  static const line = Color(0xFF191F24);
  static const lineStrong = Color(0xFF29323A);
  static const ink = Color(0xFFDEDFE6);
  static const inkDim = Color(0xFFAAB3BC);
  static const muted = Color(0xFF7F8993);
  static const neon = Color(0xFF0AE6DA);
  static const danger = Color(0xFFFF6262);
  static const warning = Color(0xFFFFB454);
}

const TextStyle kMonoStyle = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: ['Roboto Mono', 'Courier New'],
);

ThemeData buildPhantomTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: PhantomColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: PhantomColors.neon,
      onPrimary: Color(0xFF03110F),
      secondary: PhantomColors.neon,
      onSecondary: Color(0xFF03110F),
      surface: PhantomColors.panel,
      onSurface: PhantomColors.ink,
      error: PhantomColors.danger,
      onError: Colors.white,
      outline: PhantomColors.lineStrong,
    ),
  );

  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: PhantomColors.bg,
      foregroundColor: PhantomColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: PhantomColors.ink,
      displayColor: PhantomColors.ink,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: PhantomColors.panel,
      surfaceTintColor: Colors.transparent,
      indicatorColor: PhantomColors.neon.withValues(alpha: 0.14),
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? PhantomColors.neon : PhantomColors.muted,
          size: 22,
        );
      }),
    ),
    inputDecorationTheme: const InputDecorationThemeData(
      filled: true,
      fillColor: PhantomColors.sunken,
      hintStyle: TextStyle(color: PhantomColors.muted, fontFamily: 'monospace'),
      labelStyle: TextStyle(color: PhantomColors.muted),
      errorStyle: TextStyle(color: PhantomColors.danger),
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PhantomColors.lineStrong),
        borderRadius: BorderRadius.all(Radius.circular(5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PhantomColors.neon),
        borderRadius: BorderRadius.all(Radius.circular(5)),
      ),
      errorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PhantomColors.danger),
        borderRadius: BorderRadius.all(Radius.circular(5)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: PhantomColors.neon),
        borderRadius: BorderRadius.all(Radius.circular(5)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: PhantomColors.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(9)),
        side: BorderSide(color: PhantomColors.line),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF10161A),
      contentTextStyle: TextStyle(color: PhantomColors.ink),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(6)),
        side: BorderSide(color: PhantomColors.lineStrong),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PhantomColors.neon,
        foregroundColor: const Color(0xFF03110F),
        minimumSize: const Size(0, 48),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(5)),
        ),
        textStyle: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.3,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PhantomColors.neon,
        minimumSize: const Size(0, 44),
        side: const BorderSide(color: PhantomColors.neon),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(5)),
        ),
        textStyle: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: PhantomColors.neon,
        textStyle: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    sliderTheme: base.sliderTheme,
  );
}
