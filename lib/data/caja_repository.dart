import '../core/date_ranges.dart';
import '../core/supabase_client.dart';
import '../models/cierre_caja.dart';
import '../models/pago.dart';
import '../models/vencimiento.dart';

class CajaRepository {
  /// Pagos con `fecha_pago` dentro del rango (ambos extremos incluidos).
  /// Con [soloSinCerrar] deja fuera los que ya pertenecen a un cierre.
  Future<List<Pago>> getPagosEnRango(
    DateTime desde,
    DateTime hasta, {
    bool soloSinCerrar = false,
  }) async {
    var query = supabase
        .from('pagos')
        .select()
        .gte('fecha_pago', _iso(desde))
        .lte('fecha_pago', _iso(hasta));
    if (soloSinCerrar) query = query.isFilter('cierre_caja_id', null);
    final rows = await query.order('fecha_pago').order('created_at');
    return rows.map(Pago.fromMap).toList();
  }

  Future<List<Pago>> getPagosDelDia(DateTime fecha) =>
      getPagosEnRango(fecha, fecha, soloSinCerrar: true);

  Future<List<Pago>> getPagosDeLaSemana() {
    final r = rangoSemana();
    return getPagosEnRango(r.desde, r.hasta);
  }

  Future<List<Pago>> getPagosDelMes() {
    final r = rangoMes();
    return getPagosEnRango(r.desde, r.hasta);
  }

  Future<CierreCaja> cerrarCaja(DateTime fecha) async {
    final iso = fecha.toIso8601String().substring(0, 10);
    final result = await supabase.rpc('cerrar_caja', params: {'p_fecha': iso});
    return CierreCaja.fromMap(result as Map<String, dynamic>);
  }

  Future<List<Vencimiento>> getVencimientos() async {
    final rows = await supabase.from('v_vencimientos').select();
    return rows.map(Vencimiento.fromMap).toList();
  }

  static String _iso(DateTime d) => d.toIso8601String().substring(0, 10);
}
