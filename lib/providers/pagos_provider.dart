import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auditoria_repository.dart';
import '../data/pagos_repository.dart';
import '../data/suscripciones_repository.dart';
import '../models/pago.dart';
import '../models/registro_recepcion.dart';
import '../models/suscripcion.dart';

final pagosRepositoryProvider =
    Provider<PagosRepository>((_) => PagosRepository());

final auditoriaRepositoryProvider =
    Provider<AuditoriaRepository>((_) => AuditoriaRepository());

final suscripcionesRepositoryProvider =
    Provider<SuscripcionesRepository>((_) => SuscripcionesRepository());

final movimientosClienteProvider =
    FutureProvider.family<List<RegistroRecepcion>, String>((ref, clienteId) {
  return ref.read(auditoriaRepositoryProvider).getByCliente(clienteId);
});

final pagosClienteProvider =
    FutureProvider.family<List<Pago>, String>((ref, clienteId) async {
  final registros =
      await ref.watch(movimientosClienteProvider(clienteId).future);
  return ref
      .read(pagosRepositoryProvider)
      .getByCliente(clienteId, registros: registros);
});

final suscripcionesClienteProvider =
    FutureProvider.family<List<Suscripcion>, String>((ref, clienteId) {
  return ref.read(suscripcionesRepositoryProvider).getByCliente(clienteId);
});
