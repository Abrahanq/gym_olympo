class Vencimiento {
  final int numeroMembresia;
  final String nombre;
  final String apellido;
  final String cedula;
  final String telefono;
  final String plan;
  final DateTime fechaFin;
  final int diasRestantes;

  const Vencimiento({
    required this.numeroMembresia,
    required this.nombre,
    required this.apellido,
    required this.cedula,
    required this.telefono,
    required this.plan,
    required this.fechaFin,
    required this.diasRestantes,
  });

  factory Vencimiento.fromMap(Map<String, dynamic> m) => Vencimiento(
        numeroMembresia: m['numero_membresia'] as int,
        nombre: m['nombre'] as String,
        apellido: m['apellido'] as String,
        cedula: m['cedula'] as String,
        telefono: m['telefono'] as String,
        plan: m['plan'] as String,
        fechaFin: DateTime.parse(m['fecha_fin'] as String),
        diasRestantes: m['dias_restantes'] as int,
      );

  String get nombreCompleto => '$nombre $apellido';
}
