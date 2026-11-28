import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_client.dart';
import '../models/pago.dart';
import '../models/registro_recepcion.dart';
import 'auditoria_repository.dart';

class PagosRepository {
  Future<List<Pago>> getByCliente(
    String clienteId, {
    List<RegistroRecepcion>? registros,
  }) async {
    final rows = await supabase
        .from('pagos')
        .select()
        .eq('cliente_id', clienteId)
        .order('fecha_pago', ascending: false)
        .order('created_at', ascending: false);
    final pagos = rows.map(Pago.fromMap).toList();
    if (pagos.isEmpty) return pagos;

    final regs =
        registros ?? await AuditoriaRepository().getByCliente(clienteId);
    final perfilesPorId = await _cargarNombresPerfiles(
      pagos: pagos,
      registros: regs,
    );

    return enriquecerPagos(
      pagos: pagos,
      registros: regs,
      perfilesPorId: perfilesPorId,
    );
  }

  Future<Map<String, String>> _cargarNombresPerfiles({
    required List<Pago> pagos,
    required List<RegistroRecepcion> registros,
  }) async {
    final idsConAuditoria = {
      for (final r in registros)
        if (r.pagoId != null) r.pagoId!,
    };
    final suscsConAlta = {
      for (final r in registros)
        if (r.accion == 'alta' && r.suscripcionId != null) r.suscripcionId!,
    };

    final faltantes = <String>{};
    for (final p in pagos) {
      final tieneAuditoria = idsConAuditoria.contains(p.id) ||
          (p.suscripcionId != null && suscsConAlta.contains(p.suscripcionId));
      if (!tieneAuditoria &&
          p.registradoPor != null &&
          p.registradoPor!.isNotEmpty) {
        faltantes.add(p.registradoPor!);
      }
    }
    if (faltantes.isEmpty) return const {};

    try {
      final rows = await supabase
          .from('perfiles')
          .select('id, nombre')
          .inFilter('id', faltantes.toList());
      final out = <String, String>{};
      for (final row in rows) {
        final id = row['id'] as String?;
        final nombre = (row['nombre'] as String?)?.trim();
        if (id != null && nombre != null && nombre.isNotEmpty) {
          out[id] = nombre;
        }
      }
      return out;
    } on PostgrestException {
      return const {};
    }
  }

  Future<List<Pago>> getDelDia(DateTime fecha) async {
    final iso = fecha.toIso8601String().substring(0, 10);
    final rows = await supabase
        .from('pagos')
        .select()
        .eq('fecha_pago', iso)
        .order('created_at');
    return rows.map(Pago.fromMap).toList();
  }

  Future<Pago> registrar({
    required String clienteId,
    String? suscripcionId,
    required String moneda,
    required double monto,
    double? tasaCambio,
    required double montoUsd,
    required String metodo,
    String? referencia,
    String? observaciones,
  }) async {
    final uid = supabase.auth.currentUser?.id;
    final row = await supabase.from('pagos').insert({
      'cliente_id': clienteId,
      'suscripcion_id': ?suscripcionId,
      'moneda': moneda,
      'monto': monto,
      'tasa_cambio': ?tasaCambio,
      'monto_usd': montoUsd,
      'metodo': metodo,
      if (referencia != null && referencia.isNotEmpty) 'referencia': referencia,
      if (observaciones != null && observaciones.isNotEmpty)
        'observaciones': observaciones,
      'registrado_por': ?uid,
    }).select().single();
    return Pago.fromMap(row);
  }
}

/// Cruza los [pagos] de un socio con los eventos de [registros] y los nombres
/// de [perfilesPorId] para determinar quién realizó cada pago o anulación y si
/// un pago fue anulado por un contra-asiento posterior.
List<Pago> enriquecerPagos({
  required List<Pago> pagos,
  List<RegistroRecepcion> registros = const [],
  Map<String, String> perfilesPorId = const {},
}) {
  final anuladosIds = <String>{};
  for (final p in pagos) {
    final obs = p.observaciones;
    if (obs == null) continue;
    final match = RegExp(r'^Anula el pago ([0-9a-fA-F-]+)').firstMatch(obs);
    if (match != null) {
      anuladosIds.add(match.group(1)!);
    }
  }

  final regsOrdenados = [...registros]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  final operadorPorPagoId = <String, String>{};
  final operadorAltaPorSusc = <String, String>{};
  for (final r in regsOrdenados) {
    if (r.pagoId != null && !operadorPorPagoId.containsKey(r.pagoId)) {
      operadorPorPagoId[r.pagoId!] = r.operadorNombre;
    }
    if (r.accion == 'alta' &&
        r.suscripcionId != null &&
        !operadorAltaPorSusc.containsKey(r.suscripcionId)) {
      operadorAltaPorSusc[r.suscripcionId!] = r.operadorNombre;
    }
  }

  return pagos.map((p) {
    final op = operadorPorPagoId[p.id] ??
        (p.suscripcionId != null
            ? operadorAltaPorSusc[p.suscripcionId!]
            : null) ??
        (p.registradoPor != null ? perfilesPorId[p.registradoPor!] : null) ??
        extraerOperadorDeObservaciones(p.observaciones);
    return p.copyWith(
      operador: op,
      anulado: anuladosIds.contains(p.id),
    );
  }).toList();
}

String? extraerOperadorDeObservaciones(String? observaciones) {
  if (observaciones == null) return null;
  const marker = '— por ';
  final idx = observaciones.lastIndexOf(marker);
  if (idx == -1) return null;
  final nombre = observaciones.substring(idx + marker.length).trim();
  return nombre.isEmpty ? null : nombre;
}
