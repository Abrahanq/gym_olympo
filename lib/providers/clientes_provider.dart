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
