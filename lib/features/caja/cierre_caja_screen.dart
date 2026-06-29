import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/pago.dart';
import '../../providers/caja_provider.dart';

class CierreCajaScreen extends ConsumerWidget {
  const CierreCajaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pagosAsync = ref.watch(pagosHoyProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 768;

    return Scaffold(
      appBar: AppBar(
        title: Text('Cierre de caja',
            style: GoogleFonts.archivo(fontWeight: FontWeight.w800)),
        leading: BackButton(onPressed: () => context.go('/dashboard')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                DateTime.now()
                    .toLocal()
                    .toIso8601String()
                    .substring(0, 10),
                style: GoogleFonts.jetBrainsMono(
                    fontSize: 12,
                    color: isDark
                        ? OlympoColors.darkTextMute
                        : OlympoColors.lightTextMute),
              ),
            ),
          ),
        ],
      ),
      body: pagosAsync.when(
        data: (pagos) => _CajaBody(pagos: pagos, isDark: isDark, isMobile: isMobile),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}

class _CajaBody extends ConsumerWidget {
  final List<Pago> pagos;
  final bool isDark;
  final bool isMobile;
  const _CajaBody(
      {required this.pagos, required this.isDark, required this.isMobile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final totalUsd = pagos
        .where((p) => p.moneda == 'USD')
        .fold<double>(0, (s, p) => s + p.monto);
    final totalVes = pagos
        .where((p) => p.moneda == 'VES')
        .fold<double>(0, (s, p) => s + p.monto);
    final totalConsolidado = pagos.fold<double>(0, (s, p) => s + p.montoUsd);
    final accentText =
        isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return ListView(
      padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
      children: [
        // ── Resumen del día ────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(OlympoRadius.card),
            border: Border.all(color: cs.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'RESUMEN DEL DÍA',
                style: GoogleFonts.hankenGrotesk(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    letterSpacing: .06,
                    color: dimColor),
              ),
              const SizedBox(height: 14),
              _SummaryRow('Pagos en USD', formatUsd(totalUsd),
                  isDark: isDark),
              _SummaryRow('Pagos en Bs', formatVes(totalVes),
                  isDark: isDark),
              Divider(color: cs.outline, height: 24),
              _SummaryRow('Total consolidado (USD)',
                  formatUsd(totalConsolidado),
                  isDark: isDark, bold: true, accentColor: accentText),
              _SummaryRow('Cantidad de pagos', '${pagos.length}',
                  isDark: isDark),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── Lista de pagos ─────────────────────────────────────────────────
        if (pagos.isEmpty)
          _EmptyState(isDark: isDark)
        else ...[
          Text(
            'PAGOS SIN CERRAR (${pagos.length})',
            style: GoogleFonts.hankenGrotesk(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: .06,
                color: dimColor),
          ),
          const SizedBox(height: 8),
          ...pagos.map((p) => _PagoRow(pago: p, isDark: isDark)),
        ],

        const SizedBox(height: 16),
        // ── Botón cerrar caja ──────────────────────────────────────────────
        FilledButton.icon(
          icon: const Icon(Icons.lock_outline, size: 18),
          label: const Text('Cerrar caja del día'),
          onPressed: pagos.isEmpty ? null : () => _cerrar(context, ref),
        ),
      ],
    );
  }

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

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;
  final bool bold;
  final Color? accentColor;

  const _SummaryRow(this.label, this.value,
      {required this.isDark, this.bold = false, this.accentColor});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: GoogleFonts.hankenGrotesk(
                  fontSize: 14,
                  fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                  color: bold ? cs.onSurface : dimColor)),
          Text(value,
              style: GoogleFonts.jetBrainsMono(
                  fontSize: bold ? 16 : 14,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                  color: accentColor ?? cs.onSurface)),
        ],
      ),
    );
  }
}

class _PagoRow extends StatelessWidget {
  final Pago pago;
  final bool isDark;
  const _PagoRow({required this.pago, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final okText =
        isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;

    final amount = pago.moneda == 'USD'
        ? formatUsd(pago.monto)
        : '${formatVes(pago.monto)} → ${formatUsd(pago.montoUsd)}';
    final metodo = _metodoLabel(pago.metodo);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.input),
        border: Border.all(color: cs.outline),
      ),
      child: Row(
        children: [
          Icon(Icons.receipt_long_outlined, size: 18, color: okText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(amount,
                    style: GoogleFonts.jetBrainsMono(
                        fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  '$metodo${pago.referencia != null ? ' · ${pago.referencia}' : ''}',
                  style:
                      GoogleFonts.hankenGrotesk(fontSize: 12, color: dimColor),
                ),
              ],
            ),
          ),
          Text(
            formatDate(pago.fechaPago),
            style: GoogleFonts.jetBrainsMono(fontSize: 11, color: muteColor),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool isDark;
  const _EmptyState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final okText =
        isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(Icons.check_circle_outline, size: 40, color: okText),
          const SizedBox(height: 12),
          Text(
            'No hay pagos pendientes de cierre hoy.',
            textAlign: TextAlign.center,
            style: GoogleFonts.hankenGrotesk(color: dimColor),
          ),
        ],
      ),
    );
  }
}

String _metodoLabel(String metodo) => switch (metodo) {
      'efectivo' => 'Efectivo',
      'transferencia' => 'Transferencia',
      'pago_movil' => 'Pago móvil',
      _ => 'Otro',
    };
