// ─────────────────────────────────────────────────────────────────────────────
// GYM OLYMPO — Design Tokens + ThemeData
// Requiere: google_fonts: ^6.x en pubspec.yaml
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

// ── COLORES ──────────────────────────────────────────────────────────────────

class OlympoColors {
  OlympoColors._();

  // Acento lima (igual en ambos temas — se usa siempre con inkDark sobre él)
  static const accent     = Color(0xFFC6F24E);
  static const accentDark = Color(0xFFB6E23A); // pressed
  static const accentInkD = Color(0xFF13180A); // texto SOBRE acento en tema oscuro
  static const accentInkL = Color(0xFF1B2208); // texto SOBRE acento en tema claro

  // ── Tema oscuro ──
  static const darkBg       = Color(0xFF0C0D0F);
  static const darkSurface  = Color(0xFF121317);
  static const darkSurface2 = Color(0xFF16181D);
  static const darkSurface3 = Color(0xFF1D2025);
  static const darkBorder   = Color(0xFF272B32);
  static const darkText     = Color(0xFFF3F4F5);
  static const darkTextDim  = Color(0xFF9CA2AB);
  static const darkTextMute = Color(0xFF6A7078);

  static const darkAccentText = Color(0xFFC9F255);
  static const darkAccentSoft = Color(0x1FC6F24E); // 12 %

  static const darkOk       = Color(0xFFC6F24E);
  static const darkOkSoft   = Color(0x1FC6F24E);
  static const darkOkText   = Color(0xFFC9F255);
  static const darkWarn     = Color(0xFFF5B942);
  static const darkWarnSoft = Color(0x23F5B942);
  static const darkWarnText = Color(0xFFF5C25C);
  static const darkBad      = Color(0xFFFF6F60);
  static const darkBadSoft  = Color(0x20FF6F60);
  static const darkBadText  = Color(0xFFFF8475);

  // Morado — estatus "Vencido" / inactivo
  static const darkPurple     = Color(0xFF9F7AEA);
  static const darkPurpleSoft = Color(0x229F7AEA);
  static const darkPurpleText = Color(0xFFB794F6);

  // ── Tema claro ──
  static const lightBg       = Color(0xFFF3F3EF);
  static const lightSurface  = Color(0xFFFFFFFF);
  static const lightSurface2 = Color(0xFFFFFFFF);
  static const lightSurface3 = Color(0xFFF4F4F0);
  static const lightBorder   = Color(0xFFE4E3DD);
  static const lightText     = Color(0xFF16181B);
  static const lightTextDim  = Color(0xFF5B616A);
  static const lightTextMute = Color(0xFF8B9099);

  static const lightAccentText = Color(0xFF5C7C15);
  static const lightAccentSoft = Color(0x1F7AA01E);

  static const lightOk       = Color(0xFF7AA01E);
  static const lightOkSoft   = Color(0x1F7AA01E);
  static const lightOkText   = Color(0xFF5C7C15);
  static const lightWarn     = Color(0xFFD9930F);
  static const lightWarnSoft = Color(0x23D9930F);
  static const lightWarnText = Color(0xFF996807);
  static const lightBad      = Color(0xFFE2533D);
  static const lightBadSoft  = Color(0x1FE2533D);
  static const lightBadText  = Color(0xFFC23A2A);
}

// ── RADIOS ────────────────────────────────────────────────────────────────────

class OlympoRadius {
  OlympoRadius._();
  static const card   = 16.0;
  static const input  = 11.0;
  static const button = 12.0;
  static const chip   = 999.0;
  static const modal  = 20.0;
  static const avatar = 15.0;
  static const tag    =  7.0;
}

// ── TIPOGRAFÍA ────────────────────────────────────────────────────────────────
// Fuentes: Archivo (display/headings) · Hanken Grotesk (body) · JetBrains Mono (data)
// Añade al pubspec.yaml:
//   google_fonts: ^6.2.1

TextTheme _buildTextTheme(Color textColor, Color dimColor) {
  return TextTheme(
    // Display / headings — Archivo
    displayLarge: GoogleFonts.archivo(
        fontSize: 52, fontWeight: FontWeight.w800,
        letterSpacing: -1.2, color: textColor),
    displayMedium: GoogleFonts.archivo(
        fontSize: 38, fontWeight: FontWeight.w800,
        letterSpacing: -.8, color: textColor),
    displaySmall: GoogleFonts.archivo(
        fontSize: 30, fontWeight: FontWeight.w800,
        letterSpacing: -.6, color: textColor),

    // Títulos de sección — Archivo
    headlineLarge: GoogleFonts.archivo(
        fontSize: 25, fontWeight: FontWeight.w800,
        letterSpacing: -.4, color: textColor),
    headlineMedium: GoogleFonts.archivo(
        fontSize: 21, fontWeight: FontWeight.w700,
        letterSpacing: -.3, color: textColor),
    headlineSmall: GoogleFonts.archivo(
        fontSize: 18, fontWeight: FontWeight.w700, color: textColor),

    // Títulos de tarjeta — Hanken Grotesk
    titleLarge: GoogleFonts.hankenGrotesk(
        fontSize: 16, fontWeight: FontWeight.w700, color: textColor),
    titleMedium: GoogleFonts.hankenGrotesk(
        fontSize: 15, fontWeight: FontWeight.w600, color: textColor),
    titleSmall: GoogleFonts.hankenGrotesk(
        fontSize: 14, fontWeight: FontWeight.w700,
        letterSpacing: .02, color: textColor),

    // Cuerpo — Hanken Grotesk
    bodyLarge: GoogleFonts.hankenGrotesk(
        fontSize: 16, fontWeight: FontWeight.w500, color: textColor),
    bodyMedium: GoogleFonts.hankenGrotesk(
        fontSize: 14.5, fontWeight: FontWeight.w400, color: textColor),
    bodySmall: GoogleFonts.hankenGrotesk(
        fontSize: 13, fontWeight: FontWeight.w400, color: dimColor),

    // Labels — Hanken Grotesk
    labelLarge: GoogleFonts.hankenGrotesk(
        fontSize: 14, fontWeight: FontWeight.w700, color: textColor),
    labelMedium: GoogleFonts.hankenGrotesk(
        fontSize: 12.5, fontWeight: FontWeight.w600,
        letterSpacing: .04, color: dimColor),
    labelSmall: GoogleFonts.hankenGrotesk(
        fontSize: 10.5, fontWeight: FontWeight.w600,
        letterSpacing: .13, color: dimColor),
  );
}

// JetBrains Mono para cifras/códigos — úsala directamente donde necesites datos:
// GoogleFonts.jetBrainsMono(fontSize: 14, fontWeight: FontWeight.w600)

// ── STATUS HELPERS (equivalen a estatusColor / estatusBg del theme.dart original) ──

class OlympoStatus {
  OlympoStatus._();

  static Color color(String estatus, {bool dark = true}) => switch (estatus) {
    'Mensual completo' || 'Semanal completo' =>
        dark ? OlympoColors.darkOkText   : OlympoColors.lightOkText,
    'Abonado (con deuda)' =>
        dark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText,
    _ =>
        dark ? OlympoColors.darkBadText  : OlympoColors.lightBadText,
  };

  static Color bg(String estatus, {bool dark = true}) => switch (estatus) {
    'Mensual completo' || 'Semanal completo' =>
        dark ? OlympoColors.darkOkSoft   : OlympoColors.lightOkSoft,
    'Abonado (con deuda)' =>
        dark ? OlympoColors.darkWarnSoft : OlympoColors.lightWarnSoft,
    _ =>
        dark ? OlympoColors.darkBadSoft  : OlympoColors.lightBadSoft,
  };
}

// ── THEMEDATA ─────────────────────────────────────────────────────────────────

ThemeData buildDarkTheme() => _build(Brightness.dark);
ThemeData buildLightTheme() => _build(Brightness.light);

ThemeData _build(Brightness brightness) {
  final dark = brightness == Brightness.dark;

  final bg       = dark ? OlympoColors.darkBg       : OlympoColors.lightBg;
  final surface  = dark ? OlympoColors.darkSurface  : OlympoColors.lightSurface;
  final surface2 = dark ? OlympoColors.darkSurface2 : OlympoColors.lightSurface2;
  final border   = dark ? OlympoColors.darkBorder   : OlympoColors.lightBorder;
  final text     = dark ? OlympoColors.darkText     : OlympoColors.lightText;
  final textDim  = dark ? OlympoColors.darkTextDim  : OlympoColors.lightTextDim;
  final accentInk = dark ? OlympoColors.accentInkD : OlympoColors.accentInkL;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: bg,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: OlympoColors.accent,
      onPrimary: accentInk,
      primaryContainer: dark ? OlympoColors.darkAccentSoft : OlympoColors.lightAccentSoft,
      onPrimaryContainer: dark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText,
      secondary: dark ? OlympoColors.darkSurface3 : OlympoColors.lightSurface3,
      onSecondary: text,
      error: dark ? OlympoColors.darkBad : OlympoColors.lightBad,
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      surfaceContainerHighest: surface2,
      outline: border,
      outlineVariant: dark ? OlympoColors.darkBorder : OlympoColors.lightBorder,
    ),

    textTheme: _buildTextTheme(text, textDim),

    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: GoogleFonts.archivo(
          fontSize: 18, fontWeight: FontWeight.w800,
          letterSpacing: -.3, color: text),
      iconTheme: IconThemeData(color: textDim),
      shape: Border(bottom: BorderSide(color: border, width: 1)),
    ),

    cardTheme: CardThemeData(
      elevation: 0,
      color: surface2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        side: BorderSide(color: border),
      ),
      margin: const EdgeInsets.symmetric(vertical: 5),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: OlympoColors.accent,
        foregroundColor: accentInk,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(OlympoRadius.button)),
        textStyle: GoogleFonts.hankenGrotesk(
            fontSize: 15, fontWeight: FontWeight.w700),
        elevation: 0,
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: text,
        minimumSize: const Size.fromHeight(50),
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(OlympoRadius.button)),
        textStyle: GoogleFonts.hankenGrotesk(
            fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? OlympoColors.darkSurface3 : OlympoColors.lightSurface3,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OlympoRadius.input),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OlympoRadius.input),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OlympoRadius.input),
        borderSide: const BorderSide(color: OlympoColors.accent, width: 1.5),
      ),
      hintStyle: GoogleFonts.hankenGrotesk(
          fontSize: 15, color: dark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute),
      labelStyle: GoogleFonts.hankenGrotesk(fontSize: 13, color: textDim),
    ),

    chipTheme: ChipThemeData(
      backgroundColor: dark ? OlympoColors.darkSurface3 : OlympoColors.lightSurface3,
      side: BorderSide(color: border),
      shape: const StadiumBorder(),
      labelStyle: GoogleFonts.hankenGrotesk(
          fontSize: 12, fontWeight: FontWeight.w600, color: textDim),
    ),

    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 0),

    listTileTheme: ListTileThemeData(
      tileColor: surface2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        side: BorderSide(color: border),
      ),
    ),

    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: OlympoColors.accent,
    ),

    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: OlympoColors.accent,
      foregroundColor: accentInk,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OlympoRadius.button)),
      extendedTextStyle: GoogleFonts.hankenGrotesk(
          fontSize: 14.5, fontWeight: FontWeight.w700),
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: OlympoColors.accent,
      contentTextStyle: GoogleFonts.hankenGrotesk(
          fontSize: 14, fontWeight: FontWeight.w700, color: accentInk),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OlympoRadius.input)),
    ),

    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: surface,
      selectedIconTheme: const IconThemeData(color: OlympoColors.accent),
      unselectedIconTheme: IconThemeData(color: textDim),
      indicatorColor: dark ? OlympoColors.darkAccentSoft : OlympoColors.lightAccentSoft,
    ),

    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: surface,
      selectedItemColor: dark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText,
      unselectedItemColor: dark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
      selectedLabelStyle: GoogleFonts.hankenGrotesk(
          fontSize: 10.5, fontWeight: FontWeight.w600),
    ),
  );
}

// ── THEME MODE PROVIDER ───────────────────────────────────────────────────────
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);
