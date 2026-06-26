import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/bloques_repository.dart';
import '../models/bloque.dart';
import '../models/carga_bloque.dart';

final bloquesRepositoryProvider =
    Provider<BloquesRepository>((_) => BloquesRepository());

final bloquesProvider = FutureProvider<List<Bloque>>((ref) {
  return ref.read(bloquesRepositoryProvider).getBloques();
});

final cargaBloquesProvider = FutureProvider<List<CargaBloque>>((ref) {
  return ref.read(bloquesRepositoryProvider).getCarga();
});
