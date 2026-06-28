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

    // ── KPI data ─────────────────────────────────────────────────────────────
    final allClientes = clientes.valueOrNull ?? [];
    final activos = allClientes.where((c) => c.activo).length;
    final porCobrar = allClientes.where((c) => c.saldoUsd > 0.01).length;
    final porVencer = vencimientos.valueOrNull?.length ?? 0;
    final ingresosHoy =
        (pagosHoy.valueOrNull ?? []).fold<double>(0, (s, p) => s + p.montoUsd);

    return Scaffold(
      appBar: AppBar(
        title: Text('Miembros',
            style: GoogleFonts.archivo(fontWeight: FontWeight.w700)),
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
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── KPI cards ─────────────────────────────────────────────────────
          _KpiRow(
            activos: activos,
            porVencer: porVencer,
            porCobrar: porCobrar,
            ingresosHoy: ingresosHoy,
            isDark: isDark,
          ),
          // ── Vencimientos banner ───────────────────────────────────────────
          vencimientos.when(
            data: (list) => list.isEmpty
                ? const SizedBox.shrink()
                : GestureDetector(
                    onTap: () => context.go('/vencimientos'),
                    child: Container(
                      width: double.infinity,
                      color: Colors.amber.shade700,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: Colors.white),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${list.length} suscripción(es) por vencer — toca para ver',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          // ── Search ───────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar por cédula o N° membresía…',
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
                  ? const Center(child: Text('Sin resultados'))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _ClienteTile(list[i]),
                    ),
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/clientes/nuevo'),
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo cliente'),
      ),
    );
  }
}

// ── KPI row ───────────────────────────────────────────────────────────────────

class _KpiRow extends StatelessWidget {
  final int activos;
  final int porVencer;
  final int porCobrar;
  final double ingresosHoy;
  final bool isDark;

  const _KpiRow({
    required this.activos,
    required this.porVencer,
    required this.porCobrar,
    required this.ingresosHoy,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final okColor = isDark ? OlympoColors.darkOk : OlympoColors.lightOk;
    final warnColor = isDark ? OlympoColors.darkWarn : OlympoColors.lightWarn;
    final badColor = isDark ? OlympoColors.darkBad : OlympoColors.lightBad;
    final accentColor =
        isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Row(
        children: [
          _KpiCard(label: 'Activos', value: '$activos', color: okColor),
          const SizedBox(width: 8),
          _KpiCard(
              label: 'Por vencer', value: '$porVencer', color: warnColor),
          const SizedBox(width: 8),
          _KpiCard(
              label: 'Con deuda', value: '$porCobrar', color: badColor),
          const SizedBox(width: 8),
          _KpiCard(
              label: 'Hoy',
              value: '\$${ingresosHoy.toStringAsFixed(2)}',
              color: accentColor),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(OlympoRadius.card),
          border: Border.all(color: cs.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: GoogleFonts.hankenGrotesk(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                    letterSpacing: .03)),
            const SizedBox(height: 4),
            Text(value,
                style: GoogleFonts.jetBrainsMono(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ],
        ),
      ),
    );
  }
}

// ── Cliente tile ──────────────────────────────────────────────────────────────

class _ClienteTile extends StatelessWidget {
  final ClienteEstatus c;
  const _ClienteTile(this.c);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        onTap: () => context.go('/clientes/${c.clienteId}'),
        leading: CircleAvatar(
          backgroundColor: OlympoStatus.bg(c.estatus, dark: dark),
          child: Text(
            c.numeroMembresia.toString(),
            style: GoogleFonts.jetBrainsMono(
                color: OlympoStatus.color(c.estatus, dark: dark),
                fontWeight: FontWeight.w700,
                fontSize: 12),
          ),
        ),
        title: Text(c.nombreCompleto,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('CI: ${c.cedula}  ·  ${c.plan ?? 'Sin plan'}'),
        trailing: _EstatusBadge(c.estatus),
      ),
    );
  }
}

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
          style: TextStyle(
              color: OlympoStatus.color(estatus, dark: dark),
              fontSize: 12,
              fontWeight: FontWeight.w600)),
    );
  }
}
