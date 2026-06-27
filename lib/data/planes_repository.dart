import '../core/supabase_client.dart';
import '../models/plan.dart';

class PlanesRepository {
  Future<List<Plan>> getActivos() async {
    final rows = await supabase
        .from('planes')
        .select()
        .eq('activo', true)
        .order('nombre');
    return rows.map(Plan.fromMap).toList();
  }
}
