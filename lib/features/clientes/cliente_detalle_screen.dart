import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/cliente_estatus.dart';
import '../../models/pago.dart';
import '../../providers/clientes_provider.dart';
import '../../providers/pagos_provider.dart';
import 'pago_dialog.dart';
import 'renovar_dialog.dart';

class ClienteDetalleScreen extends ConsumerWidget {
  final String clienteId;
  const ClienteDetalleScreen({super.key, required this.clienteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estatusAsync = ref.watch(clienteEstatusProvider(clienteId));
    final pagosAsync = ref.watch(pagosClienteProvider(clienteId));

    return Scaffold(
      appBar: AppBar(
        title: estatusAsync.when(
          data: (e) => Text(e?.nombreCompleto ?? 'Cliente'),
          loading: () => const Text('Cargando…'),
          error: (_, _) => const Text('Cliente'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Editar datos',
            onPressed: () => context.go('/clientes/$clienteId/editar'),
          ),
        ],
      ),
      body: estatusAsync.when(
        data: (estatus) {
          if (estatus == null) {
            return const Center(child: Text('Cliente no encontrado'));
          }
          return _DetalleBody(
            estatus: estatus,
            pagosAsync: pagosAsync,
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}

class _DetalleBody extends ConsumerWidget {
  final ClienteEstatus estatus;
  final AsyncValue<List<Pago>> pagosAsync;

  const _DetalleBody({
    required this.estatus,
    required this.pagosAsync,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Tarjeta de estatus
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('N° ${estatus.numeroMembresia}  ·  CI: ${estatus.cedula}',
                          style: GoogleFonts.jetBrainsMono(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).textTheme.bodySmall?.color)),
                    ),
                    _EstatusBadge(estatus.estatus),
                  ],
                ),
                const SizedBox(height: 4),
                Text(estatus.nombreCompleto,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Text(estatus.telefono),
                if (estatus.observaciones != null && estatus.observaciones!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    const Icon(Icons.info_outline, size: 16, color: Colors.amber),
                    const SizedBox(width: 4),
                    Expanded(child: Text(estatus.observaciones!,
                        style: const TextStyle(fontStyle: FontStyle.italic))),
                  ]),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Suscripción activa
        if (estatus.suscripcionId != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Suscripción activa',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  _infoRow(context, 'Plan', estatus.plan ?? '—'),
                  _infoRow(context, 'Inicio', formatDate(estatus.fechaInicio)),
                  _infoRow(context, 'Vence', formatDate(estatus.fechaFin)),
                  if (estatus.diasRestantes != null)
                    _infoRow(context, 'Días restantes', '${estatus.diasRestantes}'),
                  const Divider(),
                  _PaymentBar(
                    pagado: estatus.pagadoUsd,
                    total: estatus.montoTotalUsd,
                  ),
                  _infoRow(context, 'Total', formatUsd(estatus.montoTotalUsd), mono: true),
                  _infoRow(context, 'Pagado', formatUsd(estatus.pagadoUsd),
                      color: Colors.green, mono: true),
                  _infoRow(context, 'Saldo pendiente', formatUsd(estatus.saldoUsd),
                      color: estatus.saldoUsd > 0 ? Colors.red : Colors.green, mono: true),
                ],
              ),
            ),
          ),

        const SizedBox(height: 12),

        // Botones de acción
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Renovar'),
                onPressed: () => _renovar(context, ref),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Abonar'),
                onPressed: () => _abonar(context, ref),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Historial de pagos
        Text('Historial de pagos',
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        pagosAsync.when(
          data: (pagos) => pagos.isEmpty
              ? const Text('Sin pagos registrados')
              : Column(
                  children: pagos.map((p) => _PagoTile(p)).toList(),
                ),
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error: $e'),
        ),
      ],
    );
  }

  Widget _infoRow(BuildContext context, String label, String value,
          {Color? color, bool mono = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
            Text(value,
                style: mono
                    ? GoogleFonts.jetBrainsMono(
                        fontWeight: FontWeight.w700, color: color)
                    : TextStyle(fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      );

  Future<void> _renovar(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => RenovarDialog(
        clienteId: estatus.clienteId,
        suscripcionActualId: estatus.suscripcionId,
      ),
    );
    if (result == true) {
      ref.invalidate(clienteEstatusProvider(estatus.clienteId));
      ref.invalidate(suscripcionesClienteProvider(estatus.clienteId));
      ref.invalidate(pagosClienteProvider(estatus.clienteId));
      ref.invalidate(clientesEstatusProvider);
    }
  }

  Future<void> _abonar(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => PagoDialog(
        clienteId: estatus.clienteId,
        suscripcionId: estatus.suscripcionId,
      ),
    );
    if (result == true) {
      ref.invalidate(clienteEstatusProvider(estatus.clienteId));
      ref.invalidate(pagosClienteProvider(estatus.clienteId));
      ref.invalidate(clientesEstatusProvider);
    }
  }
}

class _EstatusBadge extends StatelessWidget {
  final String estatus;
  const _EstatusBadge(this.estatus);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final label = switch (estatus) {
      'Mensual completo' => 'Mensual ✓',
      'Semanal completo' => 'Semanal ✓',
      'Abonado (con deuda)' => 'Abonado',
      'Pendiente por pagar' => 'Pendiente',
      _ => estatus,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: OlympoStatus.bg(estatus, dark: dark),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: OlympoStatus.color(estatus, dark: dark)),
      ),
      child: Text(label,
          style: TextStyle(
              color: OlympoStatus.color(estatus, dark: dark),
              fontWeight: FontWeight.bold)),
    );
  }
}

class _PaymentBar extends StatelessWidget {
  final double pagado;
  final double? total;
  const _PaymentBar({required this.pagado, required this.total});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pct =
        (total != null && total! > 0) ? (pagado / total!).clamp(0.0, 1.0) : 0.0;
    final barColor = pct >= 1
        ? (isDark ? OlympoColors.darkOk : OlympoColors.lightOk)
        : pct > 0.5
            ? (isDark ? OlympoColors.darkWarn : OlympoColors.lightWarn)
            : (isDark ? OlympoColors.darkBad : OlympoColors.lightBad);
    final bgColor =
        isDark ? OlympoColors.darkSurface3 : OlympoColors.lightSurface3;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('PAGO',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: .05,
                      color: dimColor)),
              Text('${(pct * 100).round()}%',
                  style: GoogleFonts.jetBrainsMono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: dimColor)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 7,
              backgroundColor: bgColor,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _PagoTile extends StatelessWidget {
  final Pago pago;
  const _PagoTile(this.pago);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        leading: Icon(
          pago.moneda == 'USD' ? Icons.attach_money : Icons.currency_exchange,
          color: Colors.green,
        ),
        title: Text(
          pago.moneda == 'USD'
              ? formatUsd(pago.monto)
              : '${formatVes(pago.monto)} (${formatUsd(pago.montoUsd)})',
          style: GoogleFonts.jetBrainsMono(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
            '${formatDate(pago.fechaPago)} · ${pago.metodo}'
            '${pago.referencia != null ? ' · Ref: ${pago.referencia}' : ''}'),
      ),
    );
  }
}
