import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Charte « Kawaii Glass » : verre dépoli givré, pastels multicolores, formes arrondies.
/// (Les noms neon/lime/aqua/yellowGreen/mint sont conservés pour le code existant ; seules les valeurs changent.)
class GG {
  static const Color bg1 = Color(0xFFFFE6F2); // fond rose (haut)
  static const Color bg2 = Color(0xFFF1E9FF); // fond lavande (bas, boîtes de dialogue)
  static const Color neon = Color(0xFF8B6CF0); // couleur principale : violet doux
  static const Color lime = Color(0xFFFF6B9D); // fréquence cardiaque : rose
  static const Color aqua = Color(0xFF3FB8FF); // SpO2 : bleu ciel
  static const Color yellowGreen = Color(0xFFF2B705); // température : jaune citron
  static const Color mint = Color(0xFFA070F5); // tension : lilas
  static const Color emerald = Color(0xFF3DD6A5); // menthe (décor)
  static const Color critical = Color(0xFFE5384F); // alerte rouge
  static const Color warning = Color(0xFFFF8A00); // alerte orange
  static const Color text = Color(0xFF3B2A57);
  static const Color muted = Color(0xFF7F6C9E);
  static const Color onAccent = Color(0xFF2E1F4A);

  /// Couleur avec opacité (0..1), sans API dépréciée.
  static Color a(Color c, double opacity) => c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());

  /// Titres et chiffres : Fredoka (police arrondie variable, axe « wght »).
  static TextStyle title(double size, {Color color = text, double weight = 700}) => TextStyle(
        fontFamily: 'Fredoka',
        fontSize: size,
        color: color,
        letterSpacing: 0.3,
        fontVariations: [ui.FontVariation('wght', weight)],
      );

  /// Texte courant : Nunito (arrondie).
  static TextStyle body(double size, {Color color = text, FontWeight weight = FontWeight.w400}) =>
      TextStyle(fontFamily: 'Nunito', fontSize: size, color: color, fontWeight: weight, height: 1.35);

  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: neon,
      brightness: Brightness.light,
    ).copyWith(primary: neon, secondary: lime, error: critical, surface: bg2);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: 'Nunito',
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: bg1,
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: a(Colors.white, 0.72),
        indicatorColor: a(lime, 0.25),
        labelTextStyle: WidgetStatePropertyAll(body(11, color: text, weight: FontWeight.w500)),
        iconTheme: const WidgetStatePropertyAll(IconThemeData(color: text)),
      ),
    );
  }
}
