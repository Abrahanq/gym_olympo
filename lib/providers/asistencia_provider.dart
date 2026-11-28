import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/date_ranges.dart';
import '../data/asistencia_repository.dart';
import '../features/asistencia/agrupar.dart';

final asistenciaRepositoryProvider =
    Provider<AsistenciaRepository>((_) => AsistenciaRepository());

final asistenciaProvider =
    FutureProvider.family<ReporteAsistencia, Rango>((ref, rango) {
  return ref.read(asistenciaRepositoryProvider).getReporte(rango);
});
