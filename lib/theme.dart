import 'package:material_ui/material_ui.dart';

ThemeData appTheme(Brightness mode) {
  final dark = mode == Brightness.dark;
  final primary = dark ? const Color(0xffb8d3ef) : const Color(0xff2b5277);
  final colors = ColorScheme.fromSeed(seedColor: primary, brightness: mode)
      .copyWith(
        primary: primary,
        onPrimary: dark ? const Color(0xff162635) : Colors.white,
        surface: dark ? const Color(0xff223142) : Colors.white,
        secondaryContainer: dark
            ? const Color(0xff30455b)
            : const Color(0xffe0edf8),
        onSurface: dark ? const Color(0xffedf2f8) : const Color(0xff202f3e),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: dark
        ? const Color(0xff172230)
        : const Color(0xffeaf4fb),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xff192939) : const Color(0xfff1f6fb),
      labelStyle: TextStyle(color: primary, fontWeight: FontWeight.w600),
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.circular(14),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: primary, width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: primary,
      inactiveTrackColor: dark
          ? const Color(0xff637b95)
          : const Color(0xff768da4),
      thumbColor: primary,
      trackHeight: 5,
      showValueIndicator: ShowValueIndicator.onDrag,
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .55)),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}
