import '../core/supabase_client.dart';
import '../models/suscripcion.dart';

class SuscripcionesRepository {
  Future<List<Suscripcion>> getByCliente(String clienteId) async {
    final rows = await supabase
        .from('suscripciones')
        .select()
        .eq('cliente_id', clienteId)
        .order('fecha_inicio', ascending: false);
    return rows.map(Suscripcion.fromMap).toList();
  }

  /// Desactiva la suscripción activa anterior y crea una nueva.
  Future<Suscripcion> renovar({
    required String clienteId,
    required String planId,
    required double montoTotalUsd,
    DateTime? fechaInicio,
  }) async {
    // desactivar activa anterior
    await supabase
        .from('suscripciones')
        .update({'activa': false})
        .eq('cliente_id', clienteId)
        .eq('activa', true);

    final inicio = fechaInicio ?? DateTime.now();
    final row = await supabase.from('suscripciones').insert({
      'cliente_id': clienteId,
      'plan_id': planId,
      'fecha_inicio': inicio.toIso8601String().substring(0, 10),
      'monto_total_usd': montoTotalUsd,
      // fecha_fin la calcula el trigger
    }).select().single();
    return Suscripcion.fromMap(row);
  }
}
