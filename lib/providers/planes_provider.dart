import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/supabase_client.dart';
import '../models/plan.dart';

final planesProvider = FutureProvider<List<Plan>>((ref) async {
  final rows = await supabase
      .from('planes')
      .select()
      .eq('activo', true)
      .order('nombre');
  return rows.map(Plan.fromMap).toList();
});
