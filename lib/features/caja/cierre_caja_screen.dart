import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/date_ranges.dart';
import '../../models/pago.dart';
import '../../models/resumen_caja.dart';
import '../../providers/caja_provider.dart';
import 'resumen_periodo.dart';

class CierreCajaScreen extends ConsumerWidget {
  const CierreCajaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = MediaQuery.sizeOf(context).width < 768;
    final padding = EdgeInsets.all(isMobile ? 16.0 : 24.0);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Cierre de caja',
              style: GoogleFonts.archivo(fontWeight: FontWeight.w800)),
          leading: BackButton(onPressed: () => context.go('/dashboard')),
          bottom: TabBar(
            labelStyle: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w700),
            tabs: const [
              Tab(text: 'Día'),
              Tab(text: 'Semana'),
              Tab(text: 'Mes'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _DiaTab(padding: padding),
            _PeriodoTab(
              provider: pagosSemanaProvider,
              titulo: 'RESUMEN DE LA SEMANA',
              rango: rangoSemana(),
              padding: padding,
            ),
            _PeriodoTab(
              provider: pagosMesProvider,
              titulo: 'RESUMEN DEL MES',
              rango: rangoMes(),
              padding: padding,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tab Día: pagos sin cerrar + botón de cierre ──────────────────────────────

class _DiaTab extends ConsumerWidget {
  final EdgeInsets padding;
  const _DiaTab({required this.padding});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pagosAsync = ref.watch(pagosHoyProvider);

    return pagosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (pagos) {
        final hoy = rangoDia();
        return ListView(
          padding: padding,
          children: [
            ResumenCard(
              titulo: 'RESUMEN DEL DÍA',
              subtitulo: labelRango(hoy.desde, hoy.hasta),
              resumen: ResumenCaja.fromPagos(pagos),
            ),
            const SizedBox(height: 16),
            if (pagos.isEmpty)
              const EmptyState(
                  mensaje: 'No hay pagos pendientes de cierre hoy.')
            else ...[
              SectionLabel('PAGOS SIN CERRAR (${pagos.length})'),
              const SizedBox(height: 8),
              ...pagos.map((p) => PagoRow(pago: p)),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.lock_outline, size: 18),
              label: const Text('Cerrar caja del día'),
              onPressed: pagos.isEmpty ? null : () => _cerrar(context, ref),
            ),
          ],
        );
      },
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
      ref.invalidate(pagosSemanaProvider);
      ref.invalidate(pagosMesProvider);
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

// ── Tabs Semana / Mes: solo lectura ──────────────────────────────────────────

class _PeriodoTab extends ConsumerWidget {
  final FutureProvider<List<Pago>> provider;
  final String titulo;
  final Rango rango;
  final EdgeInsets padding;

  const _PeriodoTab({
    required this.provider,
    required this.titulo,
    required this.rango,
    required this.padding,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pagosAsync = ref.watch(provider);

    return pagosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (pagos) {
        final resumen = ResumenCaja.fromPagos(pagos);
        return ListView(
          padding: padding,
          children: [
            ResumenCard(
              titulo: titulo,
              subtitulo: labelRango(rango.desde, rango.hasta),
              resumen: resumen,
            ),
            if (pagos.isNotEmpty) ...[
              const SizedBox(height: 16),
              DesgloseMetodos(resumen: resumen),
            ],
            const SizedBox(height: 16),
            if (pagos.isEmpty)
              const EmptyState(
                mensaje: 'No se registraron pagos en este período.',
                icono: Icons.receipt_long_outlined,
              )
            else ...[
              SectionLabel('PAGOS DEL PERÍODO (${pagos.length})'),
              const SizedBox(height: 8),
              ...pagos.map((p) => PagoRow(pago: p)),
            ],
          ],
        );
      },
    );
  }
}
