class RegistroRecepcion {
  final String id;
  final DateTime createdAt;
  final String operadorNombre;
  final String accion;
  final String? clienteId;
  final String? suscripcionId;
  final String? pagoId;
  final String detalle;

  const RegistroRecepcion({
    required this.id,
    required this.createdAt,
    required this.operadorNombre,
    required this.accion,
    this.clienteId,
    this.suscripcionId,
    this.pagoId,
    required this.detalle,
  });

  factory RegistroRecepcion.fromMap(Map<String, dynamic> m) =>
      RegistroRecepcion(
        id: m['id'] as String,
        createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
        operadorNombre: (m['operador_nombre'] as String?) ?? 'recepción',
        accion: m['accion'] as String,
        clienteId: m['cliente_id'] as String?,
        suscripcionId: m['suscripcion_id'] as String?,
        pagoId: m['pago_id'] as String?,
        detalle: (m['detalle'] as String?) ?? '',
      );

  String get accionLabel => switch (accion) {
        'dejar_pasar' => 'Dejó pasar',
        'autorizar' => 'Autorizó entrada',
        'cambiar_plan' => 'Cambió plan',
        'cobrar' => 'Cobró',
        'anular_pago' => 'Anuló pago',
        'alta' => 'Dio de alta',
        'actualizar' => 'Actualizó datos',
        _ => accion,
      };
}
