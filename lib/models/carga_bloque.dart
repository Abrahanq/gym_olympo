class CargaBloque {
  final String id;
  final String hora;
  final String turno;
  final int cupoMax;
  final int ocupados;
  final int disponibles;

  const CargaBloque({
    required this.id,
    required this.hora,
    required this.turno,
    required this.cupoMax,
    required this.ocupados,
    required this.disponibles,
  });

  factory CargaBloque.fromMap(Map<String, dynamic> m) => CargaBloque(
        id: m['id'] as String,
        hora: m['hora'] as String,
        turno: m['turno'] as String,
        cupoMax: m['cupo_max'] as int,
        ocupados: (m['ocupados'] as num?)?.toInt() ?? 0,
        disponibles: (m['disponibles'] as num?)?.toInt() ?? 0,
      );

  String get label => hora.substring(0, 5);
  bool get lleno => disponibles <= 0;
}
