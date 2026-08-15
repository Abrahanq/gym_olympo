import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/pago.dart';
import '../../models/resumen_caja.dart';

String metodoLabel(String metodo) => switch (metodo) {
      'efectivo' => 'Efectivo',
      'transferencia' => 'Transferencia',
      'pago_movil' => 'Pago móvil',
      _ => 'Otro',
    };

const _ordenMetodos = ['efectivo', 'transferencia', 'pago_movil', 'otro'];

/// Tarjeta con los totales del período: USD, Bs, consolidado y cantidad.
class ResumenCard extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final ResumenCaja resumen;

  const ResumenCard({
    super.key,
    required this.titulo,
    this.subtitulo,
    required this.resumen,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentText =
        isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  titulo,
                  style: GoogleFonts.hankenGrotesk(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      letterSpacing: .06,
                      color: dimColor),
                ),
              ),
              if (subtitulo != null)
                Text(
                  subtitulo!,
                  style: GoogleFonts.jetBrainsMono(
                      fontSize: 11, color: muteColor),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SummaryRow('Pagos en USD', formatUsd(resumen.totalUsd)),
          SummaryRow('Pagos en Bs', formatVes(resumen.totalVes)),
          Divider(color: cs.outline, height: 24),
          SummaryRow('Total consolidado (USD)',
              formatUsd(resumen.totalConsolidadoUsd),
              bold: true, accentColor: accentText),
          SummaryRow('Cantidad de pagos', '${resumen.cantidadPagos}'),
        ],
      ),
    );
  }
}

/// Desglose del consolidado en USD por método de pago.
class DesgloseMetodos extends StatelessWidget {
  final ResumenCaja resumen;
  const DesgloseMetodos({super.key, required this.resumen});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    final metodos = _ordenMetodos
        .where((m) => resumen.porMetodo.containsKey(m))
        .toList();
    if (metodos.isEmpty) return const SizedBox.shrink();

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DESGLOSE POR MÉTODO',
            style: GoogleFonts.hankenGrotesk(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: .06,
                color: dimColor),
          ),
          const SizedBox(height: 14),
          for (final m in metodos)
            SummaryRow(
              '${metodoLabel(m)} · ${resumen.porMetodo[m]!.cantidad}',
              formatUsd(resumen.porMetodo[m]!.usd),
            ),
        ],
      ),
    );
  }
}

class SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? accentColor;

  const SummaryRow(this.label, this.value,
      {super.key, this.bold = false, this.accentColor});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(label,
                style: GoogleFonts.hankenGrotesk(
                    fontSize: 14,
                    fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                    color: bold ? cs.onSurface : dimColor)),
          ),
          const SizedBox(width: 12),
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

class PagoRow extends StatelessWidget {
  final Pago pago;
  const PagoRow({super.key, required this.pago});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final okText = isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;

    final amount = pago.moneda == 'USD'
        ? formatUsd(pago.monto)
        : '${formatVes(pago.monto)} → ${formatUsd(pago.montoUsd)}';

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
          Icon(
            pago.cierreCajaId == null
                ? Icons.receipt_long_outlined
                : Icons.lock_outline,
            size: 18,
            color: pago.cierreCajaId == null ? okText : muteColor,
          ),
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
                  '${metodoLabel(pago.metodo)}'
                  '${pago.referencia != null ? ' · ${pago.referencia}' : ''}',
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

class EmptyState extends StatelessWidget {
  final String mensaje;
  final IconData icono;
  const EmptyState({
    super.key,
    required this.mensaje,
    this.icono = Icons.check_circle_outline,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final okText = isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(icono, size: 40, color: okText),
          const SizedBox(height: 12),
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: GoogleFonts.hankenGrotesk(color: dimColor),
          ),
        ],
      ),
    );
  }
}

/// Encabezado de sección en mayúsculas, p. ej. `PAGOS SIN CERRAR (3)`.
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    return Text(
      text,
      style: GoogleFonts.hankenGrotesk(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          letterSpacing: .06,
          color: dimColor),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        border: Border.all(color: cs.outline),
      ),
      child: child,
    );
  }
}
