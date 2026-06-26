import '../core/supabase_client.dart';
import '../models/cierre_caja.dart';
import '../models/pago.dart';
import '../models/vencimiento.dart';

class CajaRepository {
  Future<List<Pago>> getPagosDelDia(DateTime fecha) async {
    final iso = fecha.toIso8601String().substring(0, 10);
    final rows = await supabase
        .from('pagos')
        .select()
        .eq('fecha_pago', iso)
        .isFilter('cierre_caja_id', null)
        .order('created_at');
    return rows.map(Pago.fromMap).toList();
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
}
