// quad — tokeny kolorów. Źródło: branding/quad/tokens/quad-tokens.json
import 'package:material_ui/material_ui.dart';

class QuadColors {
  static const orange = Color(0xFFFF5A1F);
  static const graphite = Color(0xFF121417);

  static const wyklad = Color(0xFF4C6EF5);
  static const cwiczenia = Color(0xFFE39B2D);
  static const laboratorium = Color(0xFF1FA37A);
  static const seminarium = Color(0xFF9A6CE0);

  /// Tło karty zajęć: 13% koloru typu na tle ekranu.
  static Color cardTint(Color type, Color background) =>
      Color.lerp(background, type, 0.13)!;
}

ColorScheme quadLight() => const ColorScheme(
      brightness: Brightness.light,
      primary: QuadColors.orange, onPrimary: Colors.white,
      secondary: QuadColors.graphite, onSecondary: Colors.white,
      surface: Color(0xFFFFFFFF), onSurface: Color(0xFF121417),
      surfaceContainer: Color(0xFFF3F4F6),
      onSurfaceVariant: Color(0xFF5E646D),
      outline: Color(0xFFE5E7EB),
      error: Color(0xFFD92D20), onError: Colors.white,
    );

ColorScheme quadDark() => const ColorScheme(
      brightness: Brightness.dark,
      primary: QuadColors.orange, onPrimary: Colors.white,
      secondary: Color(0xFFECEEF1), onSecondary: QuadColors.graphite,
      surface: Color(0xFF0F1113), onSurface: Color(0xFFECEEF1),
      surfaceContainer: Color(0xFF181B1F),
      onSurfaceVariant: Color(0xFF9097A1),
      outline: Color(0xFF262A30),
      error: Color(0xFFF97066), onError: QuadColors.graphite,
    );
