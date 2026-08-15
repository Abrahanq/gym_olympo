import 'package:flutter/material.dart' show DateUtils;
import 'package:intl/intl.dart';

typedef Rango = ({DateTime desde, DateTime hasta});

final _diaMes = DateFormat('d MMM', 'es');
final _diaMesAnio = DateFormat('d MMM y', 'es');

/// Semana actual, de lunes a domingo.
Rango rangoSemana([DateTime? ref]) {
  final hoy = DateUtils.dateOnly(ref ?? DateTime.now());
  final lunes = hoy.subtract(Duration(days: hoy.weekday - 1));
  return (desde: lunes, hasta: lunes.add(const Duration(days: 6)));
}

/// Mes calendario actual, del día 1 al último día.
Rango rangoMes([DateTime? ref]) {
  final hoy = DateUtils.dateOnly(ref ?? DateTime.now());
  return (
    desde: DateTime(hoy.year, hoy.month, 1),
    hasta: DateTime(hoy.year, hoy.month + 1, 0),
  );
}

/// Día de hoy como rango de un solo día.
Rango rangoDia([DateTime? ref]) {
  final hoy = DateUtils.dateOnly(ref ?? DateTime.now());
  return (desde: hoy, hasta: hoy);
}

/// Etiqueta legible del rango, p. ej. `10 – 16 ago 2026` o `1 ago 2026`.
String labelRango(DateTime desde, DateTime hasta) {
  if (DateUtils.isSameDay(desde, hasta)) return _diaMesAnio.format(desde);
  final mismoMes = desde.year == hasta.year && desde.month == hasta.month;
  final izq = mismoMes ? '${desde.day}' : _diaMes.format(desde);
  return '$izq – ${_diaMesAnio.format(hasta)}';
}
