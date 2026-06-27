import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/planes_repository.dart';
import '../models/plan.dart';

final planesRepositoryProvider =
    Provider<PlanesRepository>((_) => PlanesRepository());

final planesProvider = FutureProvider<List<Plan>>((ref) {
  return ref.read(planesRepositoryProvider).getActivos();
});
