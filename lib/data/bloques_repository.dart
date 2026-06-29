import '../core/supabase_client.dart';
import '../models/bloque.dart';
import '../models/carga_bloque.dart';

class BloquesRepository {
  Future<List<Bloque>> getBloques() async {
    final rows = await supabase
        .from('bloques_horarios')
        .select()
        .eq('activo', true)
        .order('hora');
    return rows.map(Bloque.fromMap).toList();
  }

  Future<List<CargaBloque>> getCarga() async {
    final rows = await supabase.from('v_carga_bloques').select();
    return rows.map(CargaBloque.fromMap).toList();
  }

  Future<void> crearBloque({
    required String hora,
    required String turno,
    required int cupoMax,
  }) async {
    await supabase.from('bloques_horarios').insert({
      'hora': hora,
      'turno': turno,
      'cupo_max': cupoMax,
    });
  }
}
