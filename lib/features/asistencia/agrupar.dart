import 'package:flutter/material.dart' show DateUtils;
import '../../core/date_ranges.dart';
import '../../models/asistencia.dart';

/// Hora a partir de la cual una entrada cuenta como de la tarde. Los bloques
/// de hoy son 06:00 y 07:00 (mañana) y 16:00, 17:00 y 18:15 (tarde), así que
/// cualquier corte entre las 8 y las 15 da lo mismo; el mediodía es el que se
/// entiende sin explicarlo.
const kCorteMananaTarde = 12;

enum Turno {
  manana('Mañana'),
  tarde('Tarde');

  final String label;
  const Turno(this.label);
}

Turno turnoDe(DateTime hora) =>
    hora.hour < kCorteMananaTarde ? Turno.manana : Turno.tarde;

/// Una suscripción reducida a lo que el reporte necesita.
typedef InicioPlan = ({DateTime inicio, String plan});

/// El plan de la última suscripción que ya había empezado el [dia] del acceso.
///
/// No la última a secas: si el socio renovó a otro plan la semana siguiente,
/// el reporte de hoy tiene que seguir diciendo el plan que tenía hoy. Si todas
/// empiezan después (pasa con un período abierto «desde hoy» tras el acceso),
/// se usa la más vieja, que es la más cercana a ese día.
String? planDelDia(List<InicioPlan> suscripciones, DateTime dia) {
  if (suscripciones.isEmpty) return null;
  final d = DateUtils.dateOnly(dia);
  InicioPlan? mejor;
  for (final s in suscripciones) {
    if (s.inicio.isAfter(d)) continue;
    if (mejor == null || s.inicio.isAfter(mejor.inicio)) mejor = s;
  }
  mejor ??= suscripciones.reduce((a, b) => a.inicio.isBefore(b.inicio) ? a : b);
  return mejor.plan;
}

class BloqueAsistencia {
  final Turno turno;
  final List<Asistencia> filas;
  const BloqueAsistencia(this.turno, this.filas);

  int cuenta(EstadoPago e) => filas.where((f) => f.estado == e).length;
}

class DiaAsistencia {
  final DateTime dia;
  final BloqueAsistencia manana;
  final BloqueAsistencia tarde;
  /// Intentos que la puerta rechazó ese día. No van en las tablas: es un
  /// reporte de asistencia, pero el número sí importa.
  final int rechazos;

  const DiaAsistencia({
    required this.dia,
    required this.manana,
    required this.tarde,
    required this.rechazos,
  });

  List<BloqueAsistencia> get bloques => [manana, tarde];
  int get total => manana.filas.length + tarde.filas.length;
}

/// Parte las asistencias por día y, dentro de cada día, en mañana y tarde, en
/// orden cronológico. Aparecen también los días que solo tienen rechazos.
List<DiaAsistencia> agruparPorDiaYTurno(
  List<Asistencia> asistencias, {
  Map<DateTime, int> rechazosPorDia = const {},
}) {
  final porDia = <DateTime, List<Asistencia>>{};
  for (final a in asistencias) {
    porDia.putIfAbsent(DateUtils.dateOnly(a.hora), () => []).add(a);
  }
  final dias = {...porDia.keys, ...rechazosPorDia.keys.map(DateUtils.dateOnly)}
      .toList()
    ..sort();

  return dias.map((d) {
    final filas = [...?porDia[d]]..sort((a, b) => a.hora.compareTo(b.hora));
    return DiaAsistencia(
      dia: d,
      manana: BloqueAsistencia(Turno.manana,
          filas.where((f) => turnoDe(f.hora) == Turno.manana).toList()),
      tarde: BloqueAsistencia(Turno.tarde,
          filas.where((f) => turnoDe(f.hora) == Turno.tarde).toList()),
      rechazos: rechazosPorDia[d] ?? 0,
    );
  }).toList();
}

/// Lo que devuelve el repositorio: el período pedido y sus días ya agrupados.
/// Es lo único que reciben la pantalla, el PDF y el Excel, para que los tres
/// cuenten exactamente lo mismo.
class ReporteAsistencia {
  final Rango rango;
  final List<DiaAsistencia> dias;
  const ReporteAsistencia({required this.rango, required this.dias});

  int get total => dias.fold(0, (s, d) => s + d.total);
  int get rechazos => dias.fold(0, (s, d) => s + d.rechazos);
  bool get vacio => dias.every((d) => d.total == 0);
}
