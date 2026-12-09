import 'package:flutter/material.dart';

class Palette {
  const Palette({
    required this.base,
    required this.panel,
    required this.line,
    required this.ink,
    required this.dim,
    required this.faint,
    required this.green,
    required this.onGreen,
    required this.bubble,
    required this.onBubble,
    required this.danger,
    required this.dark,
  });

  final Color base;
  final Color panel;
  final Color line;
  final Color ink;
  final Color dim;
  final Color faint;
  final Color green;
  final Color onGreen;
  final Color bubble;
  final Color onBubble;
  final Color danger;
  final bool dark;

  static const Palette night = Palette(
    base: Color(0xFF1F2427),
    panel: Color(0xFF283033),
    line: Color(0xFF3D5A4B),
    ink: Color(0xFFF1F4F2),
    dim: Color(0xFFC4CCC8),
    faint: Color(0xFF8B9892),
    green: Color(0xFF74C69D),
    onGreen: Color(0xFF15241C),
    bubble: Color(0xFF356B51),
    onBubble: Color(0xFFF1F4F2),
    danger: Color(0xFFE38C7E),
    dark: true,
  );

  static const Palette day = Palette(
    base: Color(0xFFF3F5F2),
    panel: Color(0xFFE6ECE8),
    line: Color(0xFFB4CFBF),
    ink: Color(0xFF23292B),
    dim: Color(0xFF465350),
    faint: Color(0xFF7D8A84),
    green: Color(0xFF3B8A62),
    onGreen: Color(0xFFF3F5F2),
    bubble: Color(0xFF3B8A62),
    onBubble: Color(0xFFF7FAF8),
    danger: Color(0xFFB4473A),
    dark: false,
  );

  ThemeData theme() {
    final ColorScheme scheme = ColorScheme(
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: green,
      onPrimary: onGreen,
      secondary: green,
      onSecondary: onGreen,
      error: danger,
      onError: base,
      surface: base,
      onSurface: ink,
    );
    final OutlineInputBorder border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: line),
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: base,
      canvasColor: base,
      dividerColor: line,
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
        },
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: green,
        selectionColor: green.withValues(alpha: 0.3),
        selectionHandleColor: green,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        labelStyle: TextStyle(color: dim),
        hintStyle: TextStyle(color: faint),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: green, width: 1.6),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) =>
              s.contains(WidgetState.selected) ? green : faint,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) => s.contains(WidgetState.selected)
              ? green.withValues(alpha: 0.35)
              : Colors.transparent,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) =>
              s.contains(WidgetState.selected) ? green : line,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) =>
              s.contains(WidgetState.selected) ? green : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll<Color>(onGreen),
        side: BorderSide(color: dim, width: 1.6),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: panel,
        contentTextStyle: TextStyle(color: ink),
      ),
      dialogTheme: DialogThemeData(backgroundColor: panel),
    );
  }
}

class Hue extends InheritedWidget {
  const Hue({super.key, required this.palette, required super.child});

  final Palette palette;

  static Palette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Hue>()?.palette ??
      Palette.night;

  @override
  bool updateShouldNotify(Hue old) => old.palette != palette;
}
