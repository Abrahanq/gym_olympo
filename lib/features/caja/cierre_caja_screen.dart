import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/formatters.dart';
import '../../models/pago.dart';
import '../../providers/caja_provider.dart';

class CierreCajaScreen extends ConsumerWidget {
  const CierreCajaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pagosAsync = ref.watch(pagosHoyProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cierre de caja'),
        leading: BackButton(onPressed: () => context.go('/dashboard')),
      ),
      body: pagosAsync.when(
        data: (pagos) => _CajaBody(pagos: pagos),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}

class _CajaBody extends ConsumerWidget {
  final List<Pago> pagos;
  const _CajaBody({required this.pagos});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalUsd = pagos
        .where((p) => p.moneda == 'USD')
        .fold<double>(0, (s, p) => s + p.monto);
    final totalVes = pagos
        .where((p) => p.moneda == 'VES')
        .fold<double>(0, (s, p) => s + p.monto);
    final totalConsolidado = pagos.fold<double>(0, (s, p) => s + p.montoUsd);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Resumen del día',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _row('Pagos en USD', formatUsd(totalUsd)),
                _row('Pagos en Bs', formatVes(totalVes)),
                const Divider(),
                _row('Total consolidado (USD)', formatUsd(totalConsolidado),
                    bold: true),
                _row('Cantidad de pagos', '${pagos.length}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        if (pagos.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('No hay pagos pendientes de cierre hoy.',
                  textAlign: TextAlign.center),
            ),
          )
        else ...[
          Text('Pagos sin cerrar',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...pagos.map((p) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.receipt_long, color: Colors.green),
                  title: Text(
                    p.moneda == 'USD'
                        ? formatUsd(p.monto)
                        : '${formatVes(p.monto)} → ${formatUsd(p.montoUsd)}',
                    style: GoogleFonts.jetBrainsMono(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                      '${p.metodo}'
                      '${p.referencia != null ? ' · ${p.referencia}' : ''}'),
                  trailing: Text(formatDate(p.fechaPago)),
                ),
              )),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          icon: const Icon(Icons.lock_outline),
          label: const Text('Cerrar caja del día'),
          onPressed: pagos.isEmpty ? null : () => _cerrar(context, ref),
        ),
      ],
    );
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.black54)),
            Text(value,
                style: GoogleFonts.jetBrainsMono(
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w600)),
          ],
        ),
      );

  Future<void> _cerrar(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar cierre'),
        content: const Text(
            '¿Cerrar la caja del día? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cerrar caja')),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ref.read(cajaRepositoryProvider).cerrarCaja(DateTime.now());
      ref.invalidate(pagosHoyProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Caja cerrada correctamente')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cerrar caja: $e')),
        );
      }
    }
  }
}
