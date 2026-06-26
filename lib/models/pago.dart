class Pago {
  final String id;
  final String? suscripcionId;
  final String clienteId;
  final DateTime fechaPago;
  final String moneda; // 'USD' | 'VES'
  final double monto;
  final double? tasaCambio;
  final double montoUsd;
  final String metodo; // 'efectivo'|'transferencia'|'pago_movil'|'otro'
  final String? referencia;
  final String? observaciones;
  final String? cierreCajaId;
  final DateTime createdAt;

  const Pago({
    required this.id,
    this.suscripcionId,
    required this.clienteId,
    required this.fechaPago,
    required this.moneda,
    required this.monto,
    this.tasaCambio,
    required this.montoUsd,
    required this.metodo,
    this.referencia,
    this.observaciones,
    this.cierreCajaId,
    required this.createdAt,
  });

  factory Pago.fromMap(Map<String, dynamic> m) => Pago(
        id: m['id'] as String,
        suscripcionId: m['suscripcion_id'] as String?,
        clienteId: m['cliente_id'] as String,
        fechaPago: DateTime.parse(m['fecha_pago'] as String),
        moneda: m['moneda'] as String,
        monto: (m['monto'] as num).toDouble(),
        tasaCambio: m['tasa_cambio'] != null ? (m['tasa_cambio'] as num).toDouble() : null,
        montoUsd: (m['monto_usd'] as num).toDouble(),
        metodo: m['metodo'] as String,
        referencia: m['referencia'] as String?,
        observaciones: m['observaciones'] as String?,
        cierreCajaId: m['cierre_caja_id'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}
