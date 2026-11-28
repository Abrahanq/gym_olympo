import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_client.dart';
import '../models/registro_recepcion.dart';

class AuditoriaRepository {
  Future<List<RegistroRecepcion>> getByCliente(String clienteId) async {
    try {
      final rows = await supabase
          .from('registro_recepcion')
          .select()
          .eq('cliente_id', clienteId)
          .order('created_at', ascending: false);
      return rows.map(RegistroRecepcion.fromMap).toList();
    } on PostgrestException catch (e) {
      // Si la nube aún no tiene la tabla `registro_recepcion`, la ficha sigue
      // cargando los pagos con normalidad.
      if (e.code == '42P01' || e.code == 'PGRST205') {
        return const [];
      }
      rethrow;
    }
  }
}
