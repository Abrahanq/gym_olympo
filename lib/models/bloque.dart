class Bloque {
  final String id;
  final String hora;
  final String turno;
  final int cupoMax;
  final bool activo;

  const Bloque({
    required this.id,
    required this.hora,
    required this.turno,
    required this.cupoMax,
    required this.activo,
  });

  factory Bloque.fromMap(Map<String, dynamic> m) => Bloque(
        id: m['id'] as String,
        hora: m['hora'] as String,
        turno: m['turno'] as String,
        cupoMax: m['cupo_max'] as int,
        activo: m['activo'] as bool,
      );

  String get label => hora.substring(0, 5); // "06:00"
}
