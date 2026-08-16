class ClienteEstatus {
  final String clienteId;
  final int numeroMembresia;
  final String nombre;
  final String apellido;
  final String cedula;
  final String telefono;
  final bool activo;
  final String? bloqueId;
  final String? bloqueHora;
  final String? observaciones;
  final String? suscripcionId;
  final String? plan;
  final String? tipoDuracion;
  final DateTime? fechaInicio;
  final DateTime? fechaFin;
  final double? montoTotalUsd;
  final double pagadoUsd;
  final double saldoUsd;
  final String estatus;

  const ClienteEstatus({
    required this.clienteId,
    required this.numeroMembresia,
    required this.nombre,
    required this.apellido,
    required this.cedula,
    required this.telefono,
    required this.activo,
    this.bloqueId,
    this.bloqueHora,
    this.observaciones,
    this.suscripcionId,
    this.plan,
    this.tipoDuracion,
    this.fechaInicio,
    this.fechaFin,
    this.montoTotalUsd,
    required this.pagadoUsd,
    required this.saldoUsd,
    required this.estatus,
  });

  factory ClienteEstatus.fromMap(Map<String, dynamic> m) => ClienteEstatus(
        clienteId: m['cliente_id'] as String,
        numeroMembresia: m['numero_membresia'] as int,
        nombre: m['nombre'] as String,
        apellido: m['apellido'] as String,
        cedula: m['cedula'] as String,
        telefono: m['telefono'] as String,
        activo: m['activo'] as bool,
        bloqueId: m['bloque_id'] as String?,
        bloqueHora: m['bloque_hora'] as String?,
        observaciones: m['observaciones'] as String?,
        suscripcionId: m['suscripcion_id'] as String?,
        plan: m['plan'] as String?,
        tipoDuracion: m['tipo_duracion'] as String?,
        fechaInicio: m['fecha_inicio'] != null ? DateTime.parse(m['fecha_inicio'] as String) : null,
        fechaFin: m['fecha_fin'] != null ? DateTime.parse(m['fecha_fin'] as String) : null,
        montoTotalUsd: m['monto_total_usd'] != null ? (m['monto_total_usd'] as num).toDouble() : null,
        pagadoUsd: (m['pagado_usd'] as num).toDouble(),
        saldoUsd: (m['saldo_usd'] as num).toDouble(),
        estatus: m['estatus'] as String,
      );

  String get nombreCompleto => '$nombre $apellido';

  /// Vigente el día de [fechaFin] — ese día ya está pagado.
  /// Inactivo desde el día siguiente, sin período de gracia.
  bool get vigente {
    final fin = fechaFin;
    if (suscripcionId == null || fin == null) return false;
    return !fin.isBefore(_hoy);
  }

  int? get diasRestantes => fechaFin?.difference(_hoy).inDays;

  String? get horaLabel => bloqueHora?.substring(0, 5);

  /// Medianoche local: [fechaFin] viene sin hora, comparar contra
  /// `DateTime.now()` restaría un día según la hora en que se abra la app.
  static DateTime get _hoy {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }
}
