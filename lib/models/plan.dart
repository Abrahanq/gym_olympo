class Plan {
  final String id;
  final String nombre;
  final String tipoDuracion; // 'mensual' | 'semanal_fija'
  final double precioUsd;
  final bool activo;

  const Plan({
    required this.id,
    required this.nombre,
    required this.tipoDuracion,
    required this.precioUsd,
    required this.activo,
  });

  factory Plan.fromMap(Map<String, dynamic> m) => Plan(
        id: m['id'] as String,
        nombre: m['nombre'] as String,
        tipoDuracion: m['tipo_duracion'] as String,
        precioUsd: (m['precio_usd'] as num).toDouble(),
        activo: m['activo'] as bool,
      );
}
