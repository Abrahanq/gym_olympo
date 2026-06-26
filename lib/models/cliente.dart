class Cliente {
  final String id;
  final int numeroMembresia;
  final String nombre;
  final String apellido;
  final String cedula;
  final String telefono;
  final String correo;
  final String? bloqueId;
  final String? observaciones;
  final bool activo;
  final DateTime createdAt;

  const Cliente({
    required this.id,
    required this.numeroMembresia,
    required this.nombre,
    required this.apellido,
    required this.cedula,
    required this.telefono,
    required this.correo,
    this.bloqueId,
    this.observaciones,
    required this.activo,
    required this.createdAt,
  });

  factory Cliente.fromMap(Map<String, dynamic> m) => Cliente(
        id: m['id'] as String,
        numeroMembresia: m['numero_membresia'] as int,
        nombre: m['nombre'] as String,
        apellido: m['apellido'] as String,
        cedula: m['cedula'] as String,
        telefono: m['telefono'] as String,
        correo: m['correo'] as String,
        bloqueId: m['bloque_id'] as String?,
        observaciones: m['observaciones'] as String?,
        activo: m['activo'] as bool,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  String get nombreCompleto => '$nombre $apellido';
}
