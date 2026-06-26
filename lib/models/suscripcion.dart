class Suscripcion {
  final String id;
  final String clienteId;
  final String planId;
  final DateTime fechaInicio;
  final DateTime fechaFin;
  final double montoTotalUsd;
  final bool activa;
  final DateTime createdAt;

  const Suscripcion({
    required this.id,
    required this.clienteId,
    required this.planId,
    required this.fechaInicio,
    required this.fechaFin,
    required this.montoTotalUsd,
    required this.activa,
    required this.createdAt,
  });

  factory Suscripcion.fromMap(Map<String, dynamic> m) => Suscripcion(
        id: m['id'] as String,
        clienteId: m['cliente_id'] as String,
        planId: m['plan_id'] as String,
        fechaInicio: DateTime.parse(m['fecha_inicio'] as String),
        fechaFin: DateTime.parse(m['fecha_fin'] as String),
        montoTotalUsd: (m['monto_total_usd'] as num).toDouble(),
        activa: m['activa'] as bool,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  int get diasRestantes => fechaFin.difference(DateTime.now()).inDays;
}
