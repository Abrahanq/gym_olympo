import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme.dart';
import '../../models/carga_bloque.dart';
import '../../providers/bloques_provider.dart';
import 'bloque_dialog.dart';

class AforoScreen extends ConsumerWidget {
  const AforoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cargaAsync = ref.watch(cargaBloquesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text('Aforo',
            style: GoogleFonts.archivo(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
            onPressed: () => ref.invalidate(cargaBloquesProvider),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final ok = await showDialog<bool>(
              context: context, builder: (_) => const BloqueDialog());
          if (ok == true) ref.invalidate(cargaBloquesProvider);
        },
        icon: const Icon(Icons.add),
        label: Text('Nuevo bloque',
            style: GoogleFonts.archivo(fontWeight: FontWeight.w700)),
        backgroundColor: OlympoColors.accent,
        foregroundColor: OlympoColors.accentInkD,
      ),
      body: cargaAsync.when(
        data: (bloques) {
          if (bloques.isEmpty) {
            return const Center(child: Text('Sin bloques horarios'));
          }
          final manana =
              bloques.where((b) => b.turno == 'mañana').toList();
          final tardeNoche =
              bloques.where((b) => b.turno == 'tarde_noche').toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (manana.isNotEmpty) ...[
                _TurnoHeader(
                    label: 'Mañana',
                    icon: Icons.wb_sunny_outlined,
                    isDark: isDark),
                const SizedBox(height: 10),
                _BloqueGrid(bloques: manana, isDark: isDark),
                const SizedBox(height: 24),
              ],
              if (tardeNoche.isNotEmpty) ...[
                _TurnoHeader(
                    label: 'Tarde / Noche',
                    icon: Icons.nightlight_round,
                    isDark: isDark),
                const SizedBox(height: 10),
                _BloqueGrid(bloques: tardeNoche, isDark: isDark),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}

// ── Turno header ──────────────────────────────────────────────────────────────

class _TurnoHeader extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isDark;
  const _TurnoHeader(
      {required this.label, required this.icon, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    return Row(
      children: [
        Icon(icon, size: 18, color: dimColor),
        const SizedBox(width: 8),
        Text(
          label.toUpperCase(),
          style: GoogleFonts.hankenGrotesk(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: .06,
              color: dimColor),
        ),
      ],
    );
  }
}

// ── Responsive grid of bloque cards ──────────────────────────────────────────

class _BloqueGrid extends StatelessWidget {
  final List<CargaBloque> bloques;
  final bool isDark;
  const _BloqueGrid({required this.bloques, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = width < 480
        ? 2
        : width < 768
            ? 3
            : 4;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.1,
      ),
      itemCount: bloques.length,
      itemBuilder: (_, i) => _BloqueCard(b: bloques[i], isDark: isDark),
    );
  }
}

// ── Single bloque card ────────────────────────────────────────────────────────

class _BloqueCard extends StatelessWidget {
  final CargaBloque b;
  final bool isDark;
  const _BloqueCard({required this.b, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pct = b.cupoMax == 0 ? 0.0 : (b.ocupados / b.cupoMax).clamp(0.0, 1.0);

    final barColor = b.lleno
        ? (isDark ? OlympoColors.darkBad : OlympoColors.lightBad)
        : pct >= 0.75
            ? (isDark ? OlympoColors.darkWarn : OlympoColors.lightWarn)
            : (isDark ? OlympoColors.darkOk : OlympoColors.lightOk);

    final borderColor = b.lleno
        ? (isDark ? OlympoColors.darkBad : OlympoColors.lightBad)
        : cs.outline;

    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final bgColor =
        isDark ? OlympoColors.darkSurface3 : OlympoColors.lightSurface3;
    final badText =
        isDark ? OlympoColors.darkBadText : OlympoColors.lightBadText;
    final badSoft =
        isDark ? OlympoColors.darkBadSoft : OlympoColors.lightBadSoft;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Hour + LLENO badge ────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(_horaLabel(b.label),
                    style: GoogleFonts.archivo(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: cs.onSurface)),
              ),
              if (b.lleno)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: badSoft,
                    borderRadius: BorderRadius.circular(OlympoRadius.tag),
                    border: Border.all(
                        color: isDark
                            ? OlympoColors.darkBad
                            : OlympoColors.lightBad),
                  ),
                  child: Text('LLENO',
                      style: GoogleFonts.jetBrainsMono(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: badText)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // ── Progress bar ──────────────────────────────────────────────
          ClipRRect(
            borderRadius: BorderRadius.circular(OlympoRadius.chip),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: bgColor,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const Spacer(),
          // ── Stats ─────────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Stat(label: 'Ocup.', value: '${b.ocupados}', color: barColor),
              _Stat(label: 'Disp.', value: '${b.disponibles}', color: dimColor),
              _Stat(label: 'Cupo', value: '${b.cupoMax}', color: muteColor),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Stat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: GoogleFonts.jetBrainsMono(
                fontSize: 20, fontWeight: FontWeight.w700, color: color)),
        Text(label,
            style: GoogleFonts.hankenGrotesk(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

// ── "06:00" → "6:00 AM" ──────────────────────────────────────────────────────

String _horaLabel(String hora) {
  final parts = hora.split(':');
  final h = int.tryParse(parts[0]) ?? 0;
  final m = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
  final ampm = h < 12 ? 'AM' : 'PM';
  final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
  return '$h12:${m.toString().padLeft(2, '0')} $ampm';
}
