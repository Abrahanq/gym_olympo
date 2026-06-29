import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/caja_repository.dart';
import '../models/pago.dart';
import '../models/vencimiento.dart';

final cajaRepositoryProvider =
    Provider<CajaRepository>((_) => CajaRepository());

final pagosHoyProvider = FutureProvider<List<Pago>>((ref) {
  return ref.read(cajaRepositoryProvider).getPagosDelDia(DateTime.now());
});

final ingresosSemanaProvider = FutureProvider<double>((ref) async {
  final pagos = await ref.read(cajaRepositoryProvider).getPagosDeLaSemana();
  return pagos.fold<double>(0.0, (s, p) => s + p.montoUsd);
});

final vencimientosProvider = FutureProvider<List<Vencimiento>>((ref) {
  return ref.read(cajaRepositoryProvider).getVencimientos();
});
