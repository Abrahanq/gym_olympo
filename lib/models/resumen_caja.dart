import 'pago.dart';

typedef TotalMetodo = ({double usd, int cantidad});

/// Totales agregados de un conjunto de pagos (día, semana o mes).
class ResumenCaja {
  final double totalUsd;
  final double totalVes;
  final double totalConsolidadoUsd;
  final int cantidadPagos;
  final Map<String, TotalMetodo> porMetodo;

  const ResumenCaja({
    required this.totalUsd,
    required this.totalVes,
    required this.totalConsolidadoUsd,
    required this.cantidadPagos,
    required this.porMetodo,
  });

  factory ResumenCaja.fromPagos(List<Pago> pagos) {
    var usd = 0.0, ves = 0.0, consolidado = 0.0;
    final metodos = <String, TotalMetodo>{};

    for (final p in pagos) {
      if (p.moneda == 'USD') {
        usd += p.monto;
      } else {
        ves += p.monto;
      }
      consolidado += p.montoUsd;

      final actual = metodos[p.metodo] ?? (usd: 0.0, cantidad: 0);
      metodos[p.metodo] =
          (usd: actual.usd + p.montoUsd, cantidad: actual.cantidad + 1);
    }

    return ResumenCaja(
      totalUsd: usd,
      totalVes: ves,
      totalConsolidadoUsd: consolidado,
      cantidadPagos: pagos.length,
      porMetodo: metodos,
    );
  }
}
