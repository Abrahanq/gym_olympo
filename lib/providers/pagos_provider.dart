import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/pagos_repository.dart';
import '../data/suscripciones_repository.dart';
import '../models/pago.dart';
import '../models/suscripcion.dart';

final pagosRepositoryProvider =
    Provider<PagosRepository>((_) => PagosRepository());

final suscripcionesRepositoryProvider =
    Provider<SuscripcionesRepository>((_) => SuscripcionesRepository());

final pagosClienteProvider =
    FutureProvider.family<List<Pago>, String>((ref, clienteId) {
  return ref.read(pagosRepositoryProvider).getByCliente(clienteId);
});

final suscripcionesClienteProvider =
    FutureProvider.family<List<Suscripcion>, String>((ref, clienteId) {
  return ref.read(suscripcionesRepositoryProvider).getByCliente(clienteId);
});
