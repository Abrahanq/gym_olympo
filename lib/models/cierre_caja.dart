class CierreCaja {
  final String id;
  final DateTime fecha;
  final double totalUsd;
  final double totalVes;
  final double totalConsolidadoUsd;
  final int cantidadPagos;
  final DateTime cerradoAt;

  const CierreCaja({
    required this.id,
    required this.fecha,
    required this.totalUsd,
    required this.totalVes,
    required this.totalConsolidadoUsd,
    required this.cantidadPagos,
    required this.cerradoAt,
  });

  factory CierreCaja.fromMap(Map<String, dynamic> m) => CierreCaja(
        id: m['id'] as String,
        fecha: DateTime.parse(m['fecha'] as String),
        totalUsd: (m['total_usd'] as num).toDouble(),
        totalVes: (m['total_ves'] as num).toDouble(),
        totalConsolidadoUsd: (m['total_consolidado_usd'] as num).toDouble(),
        cantidadPagos: m['cantidad_pagos'] as int,
        cerradoAt: DateTime.parse(m['cerrado_at'] as String),
      );
}
