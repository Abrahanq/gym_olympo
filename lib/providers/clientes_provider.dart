import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/clientes_repository.dart';
import '../models/cliente.dart';
import '../models/cliente_estatus.dart';

final clientesRepositoryProvider =
    Provider<ClientesRepository>((_) => ClientesRepository());

final searchQueryProvider = StateProvider<String>((_) => '');

final clientesEstatusProvider =
    FutureProvider<List<ClienteEstatus>>((ref) async {
  final query = ref.watch(searchQueryProvider);
  final repo = ref.read(clientesRepositoryProvider);
  if (query.isEmpty) return repo.getEstatus();
  return repo.buscar(query);
});

final clienteEstatusProvider =
    FutureProvider.family<ClienteEstatus?, String>((ref, id) {
  return ref.read(clientesRepositoryProvider).getEstatusById(id);
});

final clienteByIdProvider =
    FutureProvider.family<Cliente?, String>((ref, id) {
  return ref.read(clientesRepositoryProvider).getById(id);
});

enum PlanFilter { todos, mensual, semanal }

final planFilterProvider = StateProvider<PlanFilter>((_) => PlanFilter.todos);

enum EstatusFilter { todos, vigentes, inactivos }

final estatusFilterProvider =
    StateProvider<EstatusFilter>((_) => EstatusFilter.todos);

/// Miembros con un período en curso que aún no está saldado, de mayor a menor
/// deuda. Los inactivos quedan fuera: no renovaron ni iniciaron, así que su
/// saldo no es cobrable.
///
/// No depende de [searchQueryProvider] — lo que se escriba en el buscador del
/// directorio no debe alterar el monto por cobrar del gimnasio.
final porCobrarProvider = FutureProvider<List<ClienteEstatus>>((ref) async {
  final todos = await ref.read(clientesRepositoryProvider).getEstatus();
  final enDeuda =
      todos.where((c) => c.vigente && c.saldoUsd > 0.01).toList();
  enDeuda.sort((a, b) => b.saldoUsd.compareTo(a.saldoUsd));
  return enDeuda;
});

/// Filtro de plan de la pantalla Por cobrar. Deliberadamente separado de
/// [planFilterProvider] para que el embudo del directorio y esta pantalla no
/// se pisen.
final porCobrarFilterProvider =
    StateProvider<PlanFilter>((_) => PlanFilter.todos);

/// Aplica un [PlanFilter] a una lista de estatus.
List<ClienteEstatus> filtrarPorPlan(
        List<ClienteEstatus> list, PlanFilter filtro) =>
    switch (filtro) {
      PlanFilter.todos => list,
      PlanFilter.mensual =>
        list.where((c) => c.tipoDuracion == 'mensual').toList(),
      PlanFilter.semanal =>
        list.where((c) => c.tipoDuracion == 'semanal_fija').toList(),
    };
