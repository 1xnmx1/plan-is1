import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'quad_colors.dart';

export 'quad_colors.dart';

/// Motyw quad: Inter w całym interfejsie, Unbounded tylko w znaku słownym.
ThemeData quadTheme(Brightness b) {
  final scheme = b == Brightness.light ? quadLight() : quadDark();
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: 'Inter');
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    dividerColor: scheme.outline,
    dividerTheme: DividerThemeData(color: scheme.outline, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 18, color: scheme.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.outline)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.outline)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.primary, width: 2)),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide(color: scheme.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      labelStyle: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outline)),
      margin: EdgeInsets.zero,
    ),
    listTileTheme: ListTileThemeData(iconColor: scheme.onSurfaceVariant),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? scheme.primary : null),
    ),
  );
}

Color typeColor(LessonType t) => switch (t) {
      LessonType.lecture => QuadColors.wyklad,
      LessonType.exercises => QuadColors.cwiczenia,
      LessonType.lab => QuadColors.laboratorium,
      LessonType.seminar => QuadColors.seminarium,
      LessonType.project => const Color(0xFF0EA5B7),
      LessonType.other => const Color(0xFF8A8F98),
    };

/// Tabularne cyfry do godzin.
const tabular = [FontFeature.tabularFigures()];
