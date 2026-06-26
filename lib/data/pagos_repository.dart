import '../core/supabase_client.dart';
import '../models/pago.dart';

class PagosRepository {
  Future<List<Pago>> getByCliente(String clienteId) async {
    final rows = await supabase
        .from('pagos')
        .select()
        .eq('cliente_id', clienteId)
        .order('fecha_pago', ascending: false);
    return rows.map(Pago.fromMap).toList();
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
      if (suscripcionId != null) 'suscripcion_id': suscripcionId,
      'moneda': moneda,
      'monto': monto,
      if (tasaCambio != null) 'tasa_cambio': tasaCambio,
      'monto_usd': montoUsd,
      'metodo': metodo,
      if (referencia != null && referencia.isNotEmpty) 'referencia': referencia,
      if (observaciones != null && observaciones.isNotEmpty)
        'observaciones': observaciones,
      if (uid != null) 'registrado_por': uid,
    }).select().single();
    return Pago.fromMap(row);
  }
}
