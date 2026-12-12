import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Ink and paper, plus four scope accents used only on badges, ring outlines and Number cards.
class Brand {
  static const ink = Color(0xFF141414);
  static const paper = Color(0xFFF6F3EE);
  static const mute = Color(0xFF5D5953);
  static const line = Color(0xFFD9D3C9);
  static const local = Color(0xFFFF4B2B);
  static const tn = Color(0xFFFFC700);
  static const india = Color(0xFF9B7BFF);
  static const world = Color(0xFF3A7BFF);

  static Color scope(String s) => switch (s) {
        'local' => local,
        'tn' => tn,
        'india' => india,
        'world' => world,
        _ => ink,
      };

  /// Text that sits on a scope colour.
  static Color onScope(String s) => s == 'tn' ? ink : Colors.white;

  /// Story headlines: plain, bold, editorial (Anek Tamil for Tamil).
  static TextStyle headline(double size, {Color color = ink, bool tamil = false}) => tamil
      ? GoogleFonts.anekTamil(fontSize: size * .86, fontWeight: FontWeight.w700, height: 1.2, color: color)
      : GoogleFonts.interTight(fontSize: size * .82, fontWeight: FontWeight.w700, height: 1.16, letterSpacing: -.3, color: color);

  /// The masthead and big editorial lines: DM Serif Display.
  static TextStyle serif(double size, {Color color = ink}) => GoogleFonts.dmSerifDisplay(fontSize: size, height: 1.05, color: color);

  /// Outlet names, set like a newspaper nameplate.
  static TextStyle outlet({Color color = ink, double size = 12.5}) =>
      GoogleFonts.dmSerifDisplay(fontSize: size, color: color, letterSpacing: .6, height: 1.1);

  /// Small spaced capitals for labels (IN 30 SECONDS, WHY IT MATTERS…).
  static TextStyle label({Color color = mute, double size = 11.5}) =>
      TextStyle(fontSize: size, letterSpacing: 1.4, fontWeight: FontWeight.w800, color: color);

  static ThemeData theme() => ThemeData(
        scaffoldBackgroundColor: paper,
        colorScheme: ColorScheme.fromSeed(seedColor: ink, surface: paper),
        textTheme: GoogleFonts.interTightTextTheme(),
        useMaterial3: true,
      );
}
