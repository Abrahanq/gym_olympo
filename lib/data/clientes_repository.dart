import '../core/supabase_client.dart';
import '../models/cliente.dart';
import '../models/cliente_estatus.dart';

class ClientesRepository {
  Future<List<ClienteEstatus>> getEstatus() async {
    final rows = await supabase
        .from('v_cliente_estatus')
        .select()
        .order('numero_membresia');
    return rows.map(ClienteEstatus.fromMap).toList();
  }

  Future<List<ClienteEstatus>> buscar(String query) async {
    final rows = await supabase
        .from('v_cliente_estatus')
        .select()
        .or('cedula.ilike.%$query%,numero_membresia.eq.${int.tryParse(query) ?? -1},nombre.ilike.%$query%,apellido.ilike.%$query%')
        .order('numero_membresia');
    return rows.map(ClienteEstatus.fromMap).toList();
  }

  Future<ClienteEstatus?> getEstatusById(String clienteId) async {
    final row = await supabase
        .from('v_cliente_estatus')
        .select()
        .eq('cliente_id', clienteId)
        .maybeSingle();
    return row == null ? null : ClienteEstatus.fromMap(row);
  }

  Future<Cliente> crear({
    required String nombre,
    required String apellido,
    required String cedula,
    required String telefono,
    required String correo,
    String? bloqueId,
    String? observaciones,
  }) async {
    final row = await supabase.from('clientes').insert({
      'nombre': nombre,
      'apellido': apellido,
      'cedula': cedula,
      'telefono': telefono,
      'correo': correo,
      'bloque_id': ?bloqueId,
      if (observaciones != null && observaciones.isNotEmpty)
        'observaciones': observaciones,
    }).select().single();
    return Cliente.fromMap(row);
  }

  Future<Cliente?> getById(String id) async {
    final row = await supabase
        .from('clientes')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Cliente.fromMap(row);
  }

  Future<void> actualizar({
    required String id,
    required String nombre,
    required String apellido,
    required String cedula,
    required String telefono,
    required String correo,
    String? bloqueId,
    String? observaciones,
  }) async {
    await supabase.from('clientes').update({
      'nombre': nombre,
      'apellido': apellido,
      'cedula': cedula,
      'telefono': telefono,
      'correo': correo,
      'bloque_id': bloqueId,
      'observaciones': observaciones,
    }).eq('id', id);
  }
}
