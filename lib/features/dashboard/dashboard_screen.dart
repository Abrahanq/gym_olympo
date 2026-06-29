import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme.dart';
import '../../models/cliente_estatus.dart';
import '../../providers/auth_provider.dart';
import '../../providers/clientes_provider.dart';
import '../../providers/caja_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientes = ref.watch(clientesEstatusProvider);
    final vencimientos = ref.watch(vencimientosProvider);
    final pagosHoy = ref.watch(pagosHoyProvider);
    final query = ref.watch(searchQueryProvider);
    final isMobile = MediaQuery.sizeOf(context).width < 768;
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    final allClientes = clientes.valueOrNull ?? [];
    final activos = allClientes.where((c) => c.activo).length;
    final porCobrar = allClientes.where((c) => c.saldoUsd > 0.01).length;
    final porVencer = vencimientos.valueOrNull?.length ?? 0;
    final ingresosHoy =
        (pagosHoy.valueOrNull ?? []).fold<double>(0, (s, p) => s + p.montoUsd);

    return Scaffold(
      appBar: AppBar(
        title: Text('Miembros',
            style: GoogleFonts.archivo(fontWeight: FontWeight.w800, fontSize: isMobile ? 20 : 24)),
        actions: [
          if (isMobile) ...[
            IconButton(
              icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
              tooltip: 'Cambiar tema',
              onPressed: () {
                ref.read(themeModeProvider.notifier).state =
                    isDark ? ThemeMode.light : ThemeMode.dark;
              },
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Salir',
              onPressed: () async {
                await ref.read(authRepositoryProvider).signOut();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
          TextButton.icon(
            onPressed: () => context.go('/clientes/nuevo'),
            icon: const Icon(Icons.add, size: 16),
            label: Text(isMobile ? 'Nuevo' : 'Nuevo cliente',
                style: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w700, fontSize: 14)),
            style: TextButton.styleFrom(
              foregroundColor: OlympoColors.accentInkD,
              backgroundColor: OlympoColors.accent,
              padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 14 : 18, vertical: isMobile ? 9 : 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(OlympoRadius.button)),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Vencimientos banner ───────────────────────────────────────────
          vencimientos.when(
            data: (list) => list.isEmpty
                ? const SizedBox.shrink()
                : _VencimientosBanner(count: list.length, isDark: isDark,
                    onTap: () => context.go('/vencimientos')),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          // ── KPI cards ─────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: _KpiGrid(
              activos: activos,
              porVencer: porVencer,
              porCobrar: porCobrar,
              ingresosHoy: ingresosHoy,
              isDark: isDark,
              isMobile: isMobile,
            ),
          ),
          // ── Search ───────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar por cédula, N° membresía o nombre…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () =>
                            ref.read(searchQueryProvider.notifier).state = '',
                      )
                    : null,
              ),
              onChanged: (v) =>
                  ref.read(searchQueryProvider.notifier).state = v,
            ),
          ),
          // ── Member list ───────────────────────────────────────────────────
          Expanded(
            child: clientes.when(
              data: (list) => list.isEmpty
                  ? _EmptyState(hasQuery: query.isNotEmpty)
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      itemCount: list.length,
                      itemBuilder: (_, i) =>
                          _MemberRow(c: list[i], isMobile: isMobile),
                    ),
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Vencimientos banner ───────────────────────────────────────────────────────

class _VencimientosBanner extends StatelessWidget {
  final int count;
  final bool isDark;
  final VoidCallback onTap;
  const _VencimientosBanner(
      {required this.count, required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final warnSoft =
        isDark ? OlympoColors.darkWarnSoft : OlympoColors.lightWarnSoft;
    final warnColor =
        isDark ? OlympoColors.darkWarn : OlympoColors.lightWarn;
    final warnText =
        isDark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: warnSoft,
          borderRadius: BorderRadius.circular(OlympoRadius.card),
          border: Border.all(color: warnColor),
        ),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: warnText, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$count suscripción(es) por vencer en los próximos días',
                style: GoogleFonts.hankenGrotesk(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: warnText),
              ),
            ),
            Icon(Icons.chevron_right, color: warnText, size: 16),
          ],
        ),
      ),
    );
  }
}

// ── KPI grid ──────────────────────────────────────────────────────────────────

class _KpiGrid extends StatelessWidget {
  final int activos;
  final int porVencer;
  final int porCobrar;
  final double ingresosHoy;
  final bool isDark;
  final bool isMobile;

  const _KpiGrid({
    required this.activos,
    required this.porVencer,
    required this.porCobrar,
    required this.ingresosHoy,
    required this.isDark,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    final okColor = isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;
    final warnColor =
        isDark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText;
    final badColor =
        isDark ? OlympoColors.darkBadText : OlympoColors.lightBadText;
    final accentColor =
        isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText;

    final cards = [
      _KpiData('Activos', '$activos', Icons.people_alt_outlined, okColor, false),
      _KpiData('Por vencer', '$porVencer', Icons.warning_amber_outlined,
          warnColor, false),
      _KpiData('Con deuda', '$porCobrar', Icons.payments_outlined, badColor, false),
      _KpiData('Ingresos hoy',
          '\$${ingresosHoy.toStringAsFixed(2)}',
          Icons.attach_money, accentColor, true),
    ];

    return GridView.count(
      crossAxisCount: isMobile ? 2 : 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: isMobile ? 1.4 : 1.6,
      children: cards.map((k) => _KpiCard(data: k, isDark: isDark)).toList(),
    );
  }
}

class _KpiData {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool mono;
  const _KpiData(this.label, this.value, this.icon, this.color, this.mono);
}

class _KpiCard extends StatelessWidget {
  final _KpiData data;
  final bool isDark;
  const _KpiCard({required this.data, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        border: Border.all(color: cs.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(data.icon, size: 16, color: data.color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(data.label.toUpperCase(),
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: dimColor,
                        letterSpacing: .05),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            data.value,
            style: data.mono
                ? GoogleFonts.jetBrainsMono(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                    letterSpacing: -.02)
                : GoogleFonts.archivo(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                    letterSpacing: -.01),
          ),
        ],
      ),
    );
  }
}

// ── Member row ────────────────────────────────────────────────────────────────

class _MemberRow extends StatelessWidget {
  final ClienteEstatus c;
  final bool isMobile;
  const _MemberRow({required this.c, required this.isMobile});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final surface3 =
        isDark ? OlympoColors.darkSurface3 : OlympoColors.lightSurface3;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;

    return GestureDetector(
      onTap: () => context.go('/clientes/${c.clienteId}'),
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
            // N° membresía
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
            // Info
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
                    '${c.cedula} · ${c.plan ?? 'Sin plan'}',
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 12.5, color: dimColor),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            // Badge (solo desktop)
            if (!isMobile) ...[
              const SizedBox(width: 8),
              _EstatusBadge(c.estatus),
            ],
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, color: muteColor, size: 16),
          ],
        ),
      ),
    );
  }
}

// ── Estatus badge ─────────────────────────────────────────────────────────────

class _EstatusBadge extends StatelessWidget {
  final String estatus;
  const _EstatusBadge(this.estatus);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final label = switch (estatus) {
      'Mensual completo' => 'Mensual',
      'Semanal completo' => 'Semanal',
      'Abonado (con deuda)' => 'Abonado',
      'Pendiente por pagar' => 'Pendiente',
      _ => estatus,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: OlympoStatus.bg(estatus, dark: dark),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: OlympoStatus.color(estatus, dark: dark)),
      ),
      child: Text(label,
          style: GoogleFonts.hankenGrotesk(
              color: OlympoStatus.color(estatus, dark: dark),
              fontSize: 12,
              fontWeight: FontWeight.w600)),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final bool hasQuery;
  const _EmptyState({required this.hasQuery});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.group_outlined, size: 40, color: muteColor),
            const SizedBox(height: 12),
            Text(
              hasQuery
                  ? 'Sin resultados para la búsqueda'
                  : 'No hay miembros registrados',
              style: GoogleFonts.hankenGrotesk(color: dimColor),
            ),
          ],
        ),
      ),
    );
  }
}
