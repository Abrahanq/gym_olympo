import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/cliente_estatus.dart';
import '../../providers/clientes_provider.dart';

/// Miembros con el período en curso sin saldar. No incluye a los inactivos:
/// quien no renovó ni inició no tiene nada que cobrársele.
class PorCobrarScreen extends ConsumerWidget {
  const PorCobrarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final porCobrar = ref.watch(porCobrarProvider);
    final filtro = ref.watch(porCobrarFilterProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final lista = filtrarPorPlan(porCobrar.valueOrNull ?? [], filtro);
    final total = lista.fold<double>(0, (s, c) => s + c.saldoUsd);

    return Scaffold(
      appBar: AppBar(
        title: Text('Por cobrar',
            style: GoogleFonts.archivo(fontWeight: FontWeight.w800)),
        actions: [
          if (lista.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: _TotalBadge(total: total, isDark: isDark)),
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: _PlanFilterBar(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              '${lista.length} ${lista.length == 1 ? 'MIEMBRO' : 'MIEMBROS'} POR COBRAR',
              style: GoogleFonts.hankenGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .08,
                  color: isDark
                      ? OlympoColors.darkTextMute
                      : OlympoColors.lightTextMute),
            ),
          ),
          Expanded(
            child: porCobrar.when(
              data: (_) => lista.isEmpty
                  ? _EmptyState(hasFilter: filtro != PlanFilter.todos)
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: lista.length,
                      itemBuilder: (_, i) =>
                          _DeudorRow(c: lista[i], isDark: isDark),
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Total badge ───────────────────────────────────────────────────────────────

class _TotalBadge extends StatelessWidget {
  final double total;
  final bool isDark;
  const _TotalBadge({required this.total, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? OlympoColors.darkBadSoft : OlympoColors.lightBadSoft,
        borderRadius: BorderRadius.circular(OlympoRadius.chip),
        border: Border.all(
            color: isDark ? OlympoColors.darkBad : OlympoColors.lightBad),
      ),
      child: Text(
        formatUsd(total),
        style: GoogleFonts.jetBrainsMono(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color:
                isDark ? OlympoColors.darkBadText : OlympoColors.lightBadText),
      ),
    );
  }
}

// ── Plan filter ───────────────────────────────────────────────────────────────

class _PlanFilterBar extends ConsumerWidget {
  const _PlanFilterBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(porCobrarFilterProvider);

    return SegmentedButton<PlanFilter>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: PlanFilter.todos,
          label: Text('Todos', key: ValueKey('pc-todos')),
        ),
        ButtonSegment(
          value: PlanFilter.mensual,
          label: Text('Mensuales', key: ValueKey('pc-mensual')),
        ),
        ButtonSegment(
          value: PlanFilter.semanal,
          label: Text('Semanales', key: ValueKey('pc-semanal')),
        ),
      ],
      selected: {filtro},
      onSelectionChanged: (s) =>
          ref.read(porCobrarFilterProvider.notifier).state = s.first,
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(
            GoogleFonts.hankenGrotesk(
                fontSize: 13.5, fontWeight: FontWeight.w600)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(OlympoRadius.chip))),
      ),
    );
  }
}

// ── Deudor row ────────────────────────────────────────────────────────────────

class _DeudorRow extends StatelessWidget {
  final ClienteEstatus c;
  final bool isDark;
  const _DeudorRow({required this.c, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final surface3 =
        isDark ? OlympoColors.darkSurface3 : OlympoColors.lightSurface3;
    final saldoColor = OlympoStatus.color(c.estatus, dark: isDark);

    final subtitleParts = [
      if (c.plan != null) c.plan!,
      if (c.horaLabel != null) c.horaLabel!,
    ];

    return GestureDetector(
      onTap: () => context.push('/clientes/${c.clienteId}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(OlympoRadius.card),
          border: Border.all(color: cs.outline),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: surface3,
                borderRadius: BorderRadius.circular(OlympoRadius.input),
                border: Border.all(color: cs.outline),
              ),
              alignment: Alignment.center,
              child: Text(
                '${c.numeroMembresia}',
                style: GoogleFonts.jetBrainsMono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: dimColor),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.nombreCompleto,
                    style: GoogleFonts.hankenGrotesk(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: cs.onSurface),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts.isNotEmpty
                        ? subtitleParts.join(' · ')
                        : 'Sin plan',
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 12.5, color: dimColor),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _vencimientoLabel(c.diasRestantes),
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 11.5, color: muteColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatUsd(c.saldoUsd),
                  style: GoogleFonts.jetBrainsMono(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: saldoColor),
                ),
                const SizedBox(height: 3),
                _EstatusBadge(c.estatus),
              ],
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, color: muteColor, size: 16),
          ],
        ),
      ),
    );
  }

  static String _vencimientoLabel(int? dias) => switch (dias) {
        null => 'Sin fecha de vencimiento',
        0 => 'Vence hoy',
        1 => 'Vence mañana',
        _ => 'Vence en $dias días',
      };
}

// ── Estatus badge ─────────────────────────────────────────────────────────────

class _EstatusBadge extends StatelessWidget {
  final String estatus;
  const _EstatusBadge(this.estatus);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final label = switch (estatus) {
      'Abonado (con deuda)' => 'Abonado',
      'Pendiente por pagar' => 'Pendiente',
      _ => estatus,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: OlympoStatus.bg(estatus, dark: dark),
        borderRadius: BorderRadius.circular(OlympoRadius.chip),
        border: Border.all(color: OlympoStatus.color(estatus, dark: dark)),
      ),
      child: Text(label,
          style: GoogleFonts.hankenGrotesk(
              color: OlympoStatus.color(estatus, dark: dark),
              fontSize: 11.5,
              fontWeight: FontWeight.w600)),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final bool hasFilter;
  const _EmptyState({required this.hasFilter});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final okText = isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
                hasFilter
                    ? Icons.filter_list_off_outlined
                    : Icons.verified_outlined,
                size: 44,
                color: hasFilter ? muteColor : okText),
            const SizedBox(height: 14),
            Text(
              hasFilter
                  ? 'Ningún miembro coincide con el filtro'
                  : 'Nadie tiene saldo pendiente',
              textAlign: TextAlign.center,
              style: GoogleFonts.hankenGrotesk(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              hasFilter
                  ? 'Prueba con otro plan.'
                  : 'Todas las suscripciones en curso están al día.',
              textAlign: TextAlign.center,
              style:
                  GoogleFonts.hankenGrotesk(fontSize: 14, color: dimColor),
            ),
          ],
        ),
      ),
    );
  }
}
