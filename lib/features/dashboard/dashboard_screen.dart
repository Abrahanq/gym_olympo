import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/formatters.dart';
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
    final ingresosSemana = ref.watch(ingresosSemanaProvider);
    final query = ref.watch(searchQueryProvider);
    final planFilter = ref.watch(planFilterProvider);
    final isMobile = MediaQuery.sizeOf(context).width < 768;
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    final allClientes = clientes.valueOrNull ?? [];
    final activos = allClientes.where((c) => c.activo).length;
    final porCobrarMonto =
        allClientes.fold<double>(0, (s, c) => s + (c.saldoUsd > 0.01 ? c.saldoUsd : 0));
    final porVencer = vencimientos.valueOrNull?.length ?? 0;
    final ingresosW = ingresosSemana.valueOrNull ?? 0.0;

    List<ClienteEstatus> applyFilter(List<ClienteEstatus> list) =>
        switch (planFilter) {
          PlanFilter.todos => list,
          PlanFilter.mensual =>
              list.where((c) => c.tipoDuracion == 'mensual').toList(),
          PlanFilter.semanal =>
              list.where((c) => c.tipoDuracion == 'semanal_fija').toList(),
        };

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Image.asset(
              isDark
                  ? 'assets/images/olympo_logo.png'
                  : 'assets/images/olympo_logo_black.png',
              width: 34,
              height: 34,
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('OLYMPO',
                    style: GoogleFonts.archivo(
                        fontWeight: FontWeight.w800,
                        fontSize: isMobile ? 14 : 16,
                        letterSpacing: .14,
                        color: Theme.of(context).colorScheme.onSurface)),
                Text('Directorio de miembros',
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? OlympoColors.darkTextDim
                            : OlympoColors.lightTextDim)),
              ],
            ),
          ],
        ),
        actions: [
          _FilterMenuButton(isDark: isDark),
          if (isMobile) ...[
            _HeaderIconBtn(
              icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              isDark: isDark,
              onTap: () {
                ref.read(themeModeProvider.notifier).state =
                    isDark ? ThemeMode.light : ThemeMode.dark;
              },
            ),
            const SizedBox(width: 6),
            _HeaderIconBtn(
              icon: Icons.logout,
              isDark: isDark,
              onTap: () async {
                await ref.read(authRepositoryProvider).signOut();
                if (context.mounted) context.go('/login');
              },
            ),
            const SizedBox(width: 12),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/clientes/nuevo'),
        backgroundColor: OlympoColors.accent,
        foregroundColor: isDark ? OlympoColors.accentInkD : OlympoColors.accentInkL,
        shape: const CircleBorder(),
        child: const Icon(Icons.person_add_alt),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Vencimientos banner ────────────────────────────────────────────
          vencimientos.when(
            data: (list) => list.isEmpty
                ? const SizedBox.shrink()
                : _VencimientosBanner(
                    count: list.length,
                    isDark: isDark,
                    onTap: () => context.go('/vencimientos')),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          // ── Search ─────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Nombre, cédula o N° de membresía…',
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
          // ── Scrollable: KPIs + section header + member list ──────────────────
          Expanded(
            child: CustomScrollView(
              slivers: [
                // KPIs → se van al scrollear
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: _KpiGrid(
                      activos: activos,
                      porVencer: porVencer,
                      porCobrarMonto: porCobrarMonto,
                      ingresosSemana: ingresosW,
                      isDark: isDark,
                      isMobile: isMobile,
                    ),
                  ),
                ),
                // Encabezado DIRECTORIO · N MIEMBROS
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                    child: clientes.whenData((list) {
                      final total = applyFilter(allClientes)
                          .where((c) => c.activo)
                          .length;
                      return Text(
                        'DIRECTORIO · $total MIEMBROS',
                        style: GoogleFonts.hankenGrotesk(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .08,
                            color: isDark
                                ? OlympoColors.darkTextMute
                                : OlympoColors.lightTextMute),
                      );
                    }).valueOrNull ??
                        const SizedBox.shrink(),
                  ),
                ),
                // Lista de miembros
                clientes.when(
                  data: (list) {
                    final filtered = applyFilter(list);
                    return filtered.isEmpty
                        ? SliverFillRemaining(
                            hasScrollBody: false,
                            child: _EmptyState(hasQuery: query.isNotEmpty),
                          )
                        : SliverPadding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            sliver: SliverList.builder(
                              itemCount: filtered.length,
                              itemBuilder: (_, i) => _MemberRow(
                                  c: filtered[i], isMobile: isMobile),
                            ),
                          );
                  },
                  loading: () => const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator())),
                  error: (e, _) => SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: Text('Error: $e'))),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Header icon button ────────────────────────────────────────────────────────

class _HeaderIconBtn extends StatelessWidget {
  final IconData icon;
  final bool isDark;
  final VoidCallback onTap;
  const _HeaderIconBtn(
      {required this.icon, required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(OlympoRadius.input),
          border: Border.all(color: cs.outline),
        ),
        alignment: Alignment.center,
        child: Icon(icon,
            size: 18,
            color: isDark
                ? OlympoColors.darkTextDim
                : OlympoColors.lightTextDim),
      ),
    );
  }
}

// ── Filter menu button ────────────────────────────────────────────────────────

class _FilterMenuButton extends ConsumerWidget {
  final bool isDark;
  const _FilterMenuButton({required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(planFilterProvider);
    final active = current != PlanFilter.todos;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return PopupMenuButton<PlanFilter>(
      tooltip: 'Filtrar directorio',
      initialValue: current,
      onSelected: (v) =>
          ref.read(planFilterProvider.notifier).state = v,
      itemBuilder: (_) => const [
        PopupMenuItem(value: PlanFilter.todos, child: Text('Todos')),
        PopupMenuItem(value: PlanFilter.mensual, child: Text('Mensuales')),
        PopupMenuItem(value: PlanFilter.semanal, child: Text('Semanales')),
      ],
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.filter_list,
              size: 20,
              color: active ? OlympoColors.accent : dimColor),
          if (active)
            Positioned(
              right: -1,
              top: -1,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: OlympoColors.accent,
                  shape: BoxShape.circle,
                ),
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
  final double porCobrarMonto;
  final double ingresosSemana;
  final bool isDark;
  final bool isMobile;

  const _KpiGrid({
    required this.activos,
    required this.porVencer,
    required this.porCobrarMonto,
    required this.ingresosSemana,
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

    final cards = [
      _KpiData('Activos', '$activos', Icons.people_alt_outlined, okColor,
          false, false),
      _KpiData('Por vencer', '$porVencer', Icons.warning_amber_outlined,
          warnColor, false, false),
      _KpiData('Por cobrar', formatUsd(porCobrarMonto),
          Icons.payments_outlined, badColor, true, false),
      _KpiData('Ingresos semana', formatUsd(ingresosSemana),
          Icons.bolt, OlympoColors.accentInkD, true, true),
    ];

    return GridView.count(
      crossAxisCount: isMobile ? 2 : 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: isMobile ? 1.9 : 2.2,
      children: cards
          .map((k) => _KpiCard(data: k, isDark: isDark))
          .toList(),
    );
  }
}

class _KpiData {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool mono;
  final bool highlight;
  const _KpiData(
      this.label, this.value, this.icon, this.color, this.mono, this.highlight);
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

    final bgColor = data.highlight ? OlympoColors.accent : cs.surface;
    final borderColor = data.highlight ? OlympoColors.accentDark : cs.outline;
    final labelColor = data.highlight
        ? (isDark ? OlympoColors.accentInkD : OlympoColors.accentInkL)
            .withValues(alpha: .7)
        : dimColor;
    final valueColor = data.highlight
        ? (isDark ? OlympoColors.accentInkD : OlympoColors.accentInkL)
        : cs.onSurface;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(data.icon, size: 14, color: data.color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(data.label.toUpperCase(),
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: labelColor,
                        letterSpacing: .05),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            data.value,
            style: data.mono
                ? GoogleFonts.jetBrainsMono(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: valueColor,
                    letterSpacing: -.02)
                : GoogleFonts.archivo(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: valueColor,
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

    final subtitleParts = [
      if (c.plan != null) c.plan!,
      if (c.horaLabel != null) c.horaLabel!,
    ];
    final subtitle =
        subtitleParts.isNotEmpty ? subtitleParts.join(' · ') : 'Sin plan';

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
                    subtitle,
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 12.5, color: dimColor),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Badge + saldo
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _EstatusBadge(c.estatus),
                if (c.saldoUsd > 0.01) ...[
                  const SizedBox(height: 4),
                  Text(
                    formatUsd(c.saldoUsd),
                    style: GoogleFonts.jetBrainsMono(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: OlympoStatus.color(c.estatus, dark: isDark)),
                  ),
                ],
              ],
            ),
            const SizedBox(width: 6),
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
