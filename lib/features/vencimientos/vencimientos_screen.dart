import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/vencimiento.dart';
import '../../providers/caja_provider.dart';

class VencimientosScreen extends ConsumerWidget {
  const VencimientosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vencAsync = ref.watch(vencimientosProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text('Vencimientos próximos',
            style: GoogleFonts.archivo(fontWeight: FontWeight.w800)),
        actions: [
          vencAsync.when(
            data: (list) => list.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark
                              ? OlympoColors.darkWarnSoft
                              : OlympoColors.lightWarnSoft,
                          borderRadius:
                              BorderRadius.circular(OlympoRadius.chip),
                          border: Border.all(
                              color: isDark
                                  ? OlympoColors.darkWarn
                                  : OlympoColors.lightWarn),
                        ),
                        child: Text(
                          '${list.length}',
                          style: GoogleFonts.jetBrainsMono(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: isDark
                                  ? OlympoColors.darkWarnText
                                  : OlympoColors.lightWarnText),
                        ),
                      ),
                    ),
                  ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: vencAsync.when(
        data: (list) {
          if (list.isEmpty) return _EmptyState(isDark: isDark);
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (_, i) => _VencimientoCard(
              v: list[i],
              isDark: isDark,
              onWhatsApp: () => _openWhatsApp(context, list[i]),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Future<void> _openWhatsApp(BuildContext context, Vencimiento v) async {
    final dias = v.diasRestantes;
    final msg = 'Hola ${v.nombre}, te recordamos que tu membresía (${v.plan}) '
        '${dias == 0 ? 'vence hoy' : 'vence en $dias día(s)'}. '
        '¡Renueva en GYM OLYMPO!';
    final url = Uri.parse(whatsappUrl(v.telefono, msg));
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir WhatsApp')),
        );
      }
    }
  }
}

// ── Vencimiento card ──────────────────────────────────────────────────────────

class _VencimientoCard extends StatelessWidget {
  final Vencimiento v;
  final bool isDark;
  final VoidCallback onWhatsApp;

  const _VencimientoCard({
    required this.v,
    required this.isDark,
    required this.onWhatsApp,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final urgente = v.diasRestantes <= 1;

    final badColor = isDark ? OlympoColors.darkBad : OlympoColors.lightBad;
    final badSoft = isDark ? OlympoColors.darkBadSoft : OlympoColors.lightBadSoft;
    final badText = isDark ? OlympoColors.darkBadText : OlympoColors.lightBadText;
    final warnColor = isDark ? OlympoColors.darkWarn : OlympoColors.lightWarn;
    final warnSoft = isDark ? OlympoColors.darkWarnSoft : OlympoColors.lightWarnSoft;
    final warnText = isDark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText;
    final muteColor = isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final dimColor = isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    final indicatorBg = urgente ? badSoft : warnSoft;
    final indicatorBorder = urgente ? badColor : warnColor;
    final indicatorText = urgente ? badText : warnText;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        border: Border.all(color: urgente ? badColor : cs.outline),
      ),
      child: Row(
        children: [
          // ── Days indicator ────────────────────────────────────────────
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: indicatorBg,
              borderRadius: BorderRadius.circular(OlympoRadius.input),
              border: Border.all(color: indicatorBorder),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${v.diasRestantes}',
                    style: GoogleFonts.jetBrainsMono(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: indicatorText,
                        height: 1)),
                Text(v.diasRestantes == 1 ? 'DÍA' : 'DÍAS',
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: indicatorText)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // ── Member info ───────────────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(v.nombreCompleto,
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 15, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                    '${v.plan} · Vence: ${formatDateOnly(v.fechaFin.toIso8601String())}',
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 12.5, color: dimColor)),
                Text(v.cedula,
                    style: GoogleFonts.jetBrainsMono(
                        fontSize: 11.5, color: muteColor)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // ── WhatsApp button ───────────────────────────────────────────
          Material(
            color: const Color(0x2225D366),
            borderRadius: BorderRadius.circular(OlympoRadius.input),
            child: InkWell(
              onTap: onWhatsApp,
              borderRadius: BorderRadius.circular(OlympoRadius.input),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(OlympoRadius.input),
                  border: Border.all(color: const Color(0x4425D366)),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.chat, size: 20, color: Color(0xFF25D366)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final bool isDark;
  const _EmptyState({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final okText =
        isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_available_outlined, size: 44, color: okText),
            const SizedBox(height: 14),
            Text('Todo en orden',
                style: GoogleFonts.hankenGrotesk(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurface)),
            const SizedBox(height: 6),
            Text('No hay membresías por vencer en los próximos días.',
                textAlign: TextAlign.center,
                style:
                    GoogleFonts.hankenGrotesk(fontSize: 14, color: dimColor)),
          ],
        ),
      ),
    );
  }
}
