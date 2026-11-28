import 'package:flutter/material.dart' show DateUtils;
import '../core/date_ranges.dart';
import '../core/supabase_client.dart';
import '../features/asistencia/agrupar.dart';
import '../models/asistencia.dart';

class AsistenciaRepository {
  static const _pageSize = 1000;
  static const _chunkSize = 100;

  /// Consulta los accesos en la nube dentro de [rango] (en hora de Venezuela,
  /// ambos extremos incluidos) y los agrupa por día y turno.
  ///
  /// Nota: `accesos` en la nube no incluye `sentido`. Mientras la fase 11
  /// (registro de salidas) siga apagada en `olympo_puerta`, todas las filas son
  /// entradas. Si algún día se enciende `app.registrar_salida`, habrá que
  /// sincronizar `sentido` y filtrar `sentido = 'entrada'` aquí.
  Future<ReporteAsistencia> getReporte(Rango rango) async {
    final desde = DateUtils.dateOnly(rango.desde);
    final hasta = DateUtils.dateOnly(rango.hasta);

    final inicioIso = _inicioDiaVeIso(desde);
    final finExclusivoIso = _inicioDiaVeIso(hasta.add(const Duration(days: 1)));

    final accesos = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final page = await supabase
          .from('accesos')
          .select('cliente_id, fecha_hora, metodo, permitido, razon_rechazo')
          .gte('fecha_hora', inicioIso)
          .lt('fecha_hora', finExclusivoIso)
          .order('fecha_hora', ascending: true)
          .range(offset, offset + _pageSize - 1);
      accesos.addAll(page);
      if (page.length < _pageSize) break;
      offset += _pageSize;
    }

    final permitidos = <({
      DateTime horaVe,
      String? clienteId,
      String metodo,
      String motivo,
    })>[];
    final rechazosPorDia = <DateTime, int>{};
    final clienteIds = <String>{};

    for (final row in accesos) {
      final rawFecha = row['fecha_hora'] as String?;
      if (rawFecha == null) continue;
      final horaVe = aHoraVenezuela(DateTime.parse(rawFecha));
      final permitido = (row['permitido'] as bool?) ?? false;

      if (!permitido) {
        final dia = DateUtils.dateOnly(horaVe);
        rechazosPorDia[dia] = (rechazosPorDia[dia] ?? 0) + 1;
        continue;
      }

      final clienteId = row['cliente_id'] as String?;
      if (clienteId != null && clienteId.isNotEmpty) {
        clienteIds.add(clienteId);
      }
      permitidos.add((
        horaVe: horaVe,
        clienteId: clienteId,
        metodo: (row['metodo'] as String?) ?? '',
        motivo: (row['razon_rechazo'] as String?) ?? '',
      ));
    }

    // Consultas separadas para no depender de una FK `accesos.cliente_id`
    // en PostgREST.
    final clientesPorId = <String, Map<String, dynamic>>{};
    final subsPorCliente = <String, List<InicioPlan>>{};

    if (clienteIds.isNotEmpty) {
      for (final chunk in _chunks(clienteIds.toList(), _chunkSize)) {
        final clientesRows = await supabase
            .from('clientes')
            .select('id, numero_membresia, nombre, apellido, cedula')
            .inFilter('id', chunk);
        for (final c in clientesRows) {
          final id = c['id'] as String?;
          if (id != null) clientesPorId[id] = c;
        }

        final subsRows = await supabase
            .from('suscripciones')
            .select('cliente_id, fecha_inicio, planes(nombre)')
            .inFilter('cliente_id', chunk);
        for (final s in subsRows) {
          final cid = s['cliente_id'] as String?;
          final rawInicio = s['fecha_inicio'] as String?;
          final planMap = s['planes'] as Map<String, dynamic>?;
          final planNombre = planMap?['nombre'] as String?;
          if (cid == null || rawInicio == null || planNombre == null) continue;
          final inicio = DateUtils.dateOnly(DateTime.parse(rawInicio));
          subsPorCliente
              .putIfAbsent(cid, () => [])
              .add((inicio: inicio, plan: planNombre));
        }
      }
    }

    final asistencias = permitidos.map((a) {
      final c = a.clienteId == null ? null : clientesPorId[a.clienteId];
      final nombre = c == null
          ? 'Socio desconocido'
          : '${c['nombre'] ?? ''} ${c['apellido'] ?? ''}'.trim();
      final subs = a.clienteId == null
          ? const <InicioPlan>[]
          : (subsPorCliente[a.clienteId] ?? const <InicioPlan>[]);

      return Asistencia(
        hora: a.horaVe,
        clienteId: a.clienteId,
        numeroMembresia: (c?['numero_membresia'] as num?)?.toInt(),
        nombre: nombre.isEmpty ? 'Socio sin nombre' : nombre,
        cedula: c?['cedula'] as String?,
        plan: planDelDia(subs, a.horaVe),
        metodo: a.metodo,
        motivo: a.motivo,
        estado: clasificarEstadoPago(a.metodo, a.motivo),
      );
    }).toList();

    return ReporteAsistencia(
      rango: (desde: desde, hasta: hasta),
      dias: agruparPorDiaYTurno(asistencias, rechazosPorDia: rechazosPorDia),
    );
  }

  static String _inicioDiaVeIso(DateTime d) {
    final yyyy = d.year.toString().padLeft(4, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '$yyyy-$mm-${dd}T00:00:00-04:00';
  }

  static Iterable<List<T>> _chunks<T>(List<T> items, int size) sync* {
    for (var i = 0; i < items.length; i += size) {
      final end = (i + size < items.length) ? i + size : items.length;
      yield items.sublist(i, end);
    }
  }
}
