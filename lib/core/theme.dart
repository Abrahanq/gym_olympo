import 'package:flutter/material.dart';

const _primary = Color(0xFF1A237E);   // azul oscuro gimnasio
const _secondary = Color(0xFF283593);

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _primary,
      secondary: _secondary,
      brightness: Brightness.light,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: _primary,
      foregroundColor: Colors.white,
      elevation: 2,
    ),
    cardTheme: CardThemeData(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
  );
}

// Badge de estatus
Color estatusColor(String estatus) => switch (estatus) {
  'Mensual completo' || 'Semanal completo' => Colors.green.shade600,
  'Abonado (con deuda)' => Colors.amber.shade700,
  _ => Colors.red.shade600,
};

Color estatusBg(String estatus) => switch (estatus) {
  'Mensual completo' || 'Semanal completo' => Colors.green.shade50,
  'Abonado (con deuda)' => Colors.amber.shade50,
  _ => Colors.red.shade50,
};
