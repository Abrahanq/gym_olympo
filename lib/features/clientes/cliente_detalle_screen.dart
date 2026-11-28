import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/cliente_estatus.dart';
import '../../models/pago.dart';
import '../../models/registro_recepcion.dart';
import '../../providers/clientes_provider.dart';
import '../../providers/pagos_provider.dart';
import 'pago_dialog.dart';
import 'renovar_dialog.dart';

class ClienteDetalleScreen extends ConsumerWidget {
  final String clienteId;
  const ClienteDetalleScreen({super.key, required this.clienteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estatusAsync = ref.watch(clienteEstatusProvider(clienteId));
    final pagosAsync = ref.watch(pagosClienteProvider(clienteId));
    final movimientosAsync = ref.watch(movimientosClienteProvider(clienteId));

    return Scaffold(
      appBar: AppBar(
        title: estatusAsync.when(
          data: (e) => Text(e?.nombreCompleto ?? 'Cliente'),
          loading: () => const Text('Cargando…'),
          error: (_, _) => const Text('Cliente'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Editar datos',
            onPressed: () => context.push('/clientes/$clienteId/editar'),
          ),
        ],
      ),
      body: estatusAsync.when(
        data: (estatus) {
          if (estatus == null) {
            return const Center(child: Text('Cliente no encontrado'));
          }
          return _DetalleBody(
            estatus: estatus,
            pagosAsync: pagosAsync,
            movimientosAsync: movimientosAsync,
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}

class _DetalleBody extends ConsumerWidget {
  final ClienteEstatus estatus;
  final AsyncValue<List<Pago>> pagosAsync;
  final AsyncValue<List<RegistroRecepcion>> movimientosAsync;

  const _DetalleBody({
    required this.estatus,
    required this.pagosAsync,
    required this.movimientosAsync,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final isMobile = MediaQuery.sizeOf(context).width < 768;
    final padding = isMobile ? 16.0 : 24.0;

    return ListView(
      padding: EdgeInsets.all(padding),
      children: [
        // ── Tarjeta identidad ──────────────────────────────────────────────
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'N° ${estatus.numeroMembresia} · CI: ${estatus.cedula}',
                          style: GoogleFonts.jetBrainsMono(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? OlympoColors.darkTextDim
                                  : OlympoColors.lightTextDim),
                        ),
                        const SizedBox(height: 4),
                        Text(estatus.nombreCompleto,
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: cs.onSurface)),
                        const SizedBox(height: 2),
                        Text(estatus.telefono,
                            style: GoogleFonts.hankenGrotesk(
                                fontSize: 14,
                                color: isDark
                                    ? OlympoColors.darkTextDim
                                    : OlympoColors.lightTextDim)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _EstatusBadge(estatus.estatus),
                ],
              ),
              if (estatus.observaciones != null &&
                  estatus.observaciones!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: isDark
                        ? OlympoColors.darkWarnSoft
                        : OlympoColors.lightWarnSoft,
                    borderRadius:
                        BorderRadius.circular(OlympoRadius.input),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline,
                          size: 16,
                          color: isDark
                              ? OlympoColors.darkWarnText
                              : OlympoColors.lightWarnText),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          estatus.observaciones!,
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 13.5,
                              color: isDark
                                  ? OlympoColors.darkWarnText
                                  : OlympoColors.lightWarnText),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ── Suscripción activa ─────────────────────────────────────────────
        if (estatus.suscripcionId != null) ...[
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionTitle('Suscripción activa', isDark: isDark),
                const SizedBox(height: 6),
                _InfoRow('Plan', estatus.plan ?? '—', isDark: isDark),
                _InfoRow('Inicio', formatDate(estatus.fechaInicio), isDark: isDark),
                _InfoRow('Vence', formatDate(estatus.fechaFin), isDark: isDark),
                if (estatus.diasRestantes != null)
                  _InfoRow(
                    'Días restantes',
                    '${estatus.diasRestantes} día${estatus.diasRestantes != 1 ? 's' : ''}',
                    isDark: isDark,
                    highlight: estatus.diasRestantes! <= 3 ? 'warn' : null,
                  ),
                const SizedBox(height: 12),
                // Barra de pago
                _PaymentBar(
                    pagado: estatus.pagadoUsd, total: estatus.montoTotalUsd),
                Divider(color: cs.outline, height: 20),
                _InfoRow('Total', formatUsd(estatus.montoTotalUsd),
                    isDark: isDark, mono: true),
                _InfoRow('Pagado', formatUsd(estatus.pagadoUsd),
                    isDark: isDark, mono: true, highlight: 'ok'),
                _InfoRow(
                    'Saldo pendiente', formatUsd(estatus.saldoUsd),
                    isDark: isDark,
                    mono: true,
                    highlight: estatus.saldoUsd > 0 ? 'bad' : 'ok'),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // ── Acciones ───────────────────────────────────────────────────────
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.refresh, size: 17),
                label: const Text('Renovar'),
                onPressed: () => _renovar(context, ref),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.payments_outlined, size: 17),
                label: const Text('Abonar'),
                onPressed: () => _abonar(context, ref),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // ── Historial de pagos ─────────────────────────────────────────────
        _SectionTitle('Historial de pagos', isDark: isDark),
        const SizedBox(height: 8),
        pagosAsync.when(
          data: (pagos) => pagos.isEmpty
              ? Text('Sin pagos registrados',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 14,
                      color: isDark
                          ? OlympoColors.darkTextDim
                          : OlympoColors.lightTextDim))
              : Column(
                  children:
                      pagos.map((p) => _PagoRow(pago: p, isDark: isDark)).toList(),
                ),
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error: $e'),
        ),
        const SizedBox(height: 20),

        // ── Actividad y modificaciones ─────────────────────────────────────
        _SectionTitle('Actividad y modificaciones', isDark: isDark),
        const SizedBox(height: 8),
        movimientosAsync.when(
          data: (movs) => movs.isEmpty
              ? Text('Sin modificaciones registradas',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 14,
                      color: isDark
                          ? OlympoColors.darkTextDim
                          : OlympoColors.lightTextDim))
              : Column(
                  children: movs
                      .map((m) => _MovimientoRow(movimiento: m, isDark: isDark))
                      .toList(),
                ),
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error: $e'),
        ),
      ],
    );
  }

  Future<void> _renovar(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => RenovarDialog(
        clienteId: estatus.clienteId,
        suscripcionActualId: estatus.suscripcionId,
      ),
    );
    if (result == true) {
      ref.invalidate(clienteEstatusProvider(estatus.clienteId));
      ref.invalidate(suscripcionesClienteProvider(estatus.clienteId));
      ref.invalidate(pagosClienteProvider(estatus.clienteId));
      ref.invalidate(movimientosClienteProvider(estatus.clienteId));
      ref.invalidate(clientesEstatusProvider);
    }
  }

  Future<void> _abonar(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => PagoDialog(
        clienteId: estatus.clienteId,
        suscripcionId: estatus.suscripcionId,
      ),
    );
    if (result == true) {
      ref.invalidate(clienteEstatusProvider(estatus.clienteId));
      ref.invalidate(pagosClienteProvider(estatus.clienteId));
      ref.invalidate(movimientosClienteProvider(estatus.clienteId));
      ref.invalidate(clientesEstatusProvider);
    }
  }
}

// ── Widgets internos ──────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        border: Border.all(color: cs.outline),
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final bool isDark;
  const _SectionTitle(this.text, {required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.hankenGrotesk(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          letterSpacing: .06,
          color: isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;
  final bool mono;
  final String? highlight; // 'ok' | 'warn' | 'bad'

  const _InfoRow(this.label, this.value,
      {required this.isDark, this.mono = false, this.highlight});

  @override
  Widget build(BuildContext context) {
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    Color valueColor;
    if (highlight == 'ok') {
      valueColor = isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;
    } else if (highlight == 'warn') {
      valueColor =
          isDark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText;
    } else if (highlight == 'bad') {
      valueColor =
          isDark ? OlympoColors.darkBadText : OlympoColors.lightBadText;
    } else {
      valueColor = Theme.of(context).colorScheme.onSurface;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: GoogleFonts.hankenGrotesk(
                  fontSize: 13.5, color: dimColor)),
          mono
              ? Text(value,
                  style: GoogleFonts.jetBrainsMono(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: valueColor))
              : Text(value,
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: valueColor)),
        ],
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
      'Mensual completo' => 'Mensual ✓',
      'Semanal completo' => 'Semanal ✓',
      'Abonado (con deuda)' => 'Abonado',
      'Pendiente por pagar' => 'Pendiente',
      _ => estatus,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: OlympoStatus.bg(estatus, dark: dark),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: OlympoStatus.color(estatus, dark: dark)),
      ),
      child: Text(label,
          style: GoogleFonts.hankenGrotesk(
              color: OlympoStatus.color(estatus, dark: dark),
              fontWeight: FontWeight.w700,
              fontSize: 12)),
    );
  }
}

class _PaymentBar extends StatelessWidget {
  final double pagado;
  final double? total;
  const _PaymentBar({required this.pagado, required this.total});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pct =
        (total != null && total! > 0) ? (pagado / total!).clamp(0.0, 1.0) : 0.0;
    final barColor = pct >= 1
        ? (isDark ? OlympoColors.darkOk : OlympoColors.lightOk)
        : pct > 0.5
            ? (isDark ? OlympoColors.darkWarn : OlympoColors.lightWarn)
            : (isDark ? OlympoColors.darkBad : OlympoColors.lightBad);
    final bgColor =
        isDark ? OlympoColors.darkSurface3 : OlympoColors.lightSurface3;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('PAGO',
                style: GoogleFonts.hankenGrotesk(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .04,
                    color: dimColor)),
            Text('${(pct * 100).round()}%',
                style: GoogleFonts.jetBrainsMono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: dimColor)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(OlympoRadius.chip),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 7,
            backgroundColor: bgColor,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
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
    final okText =
        isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;
    final badText =
        isDark ? OlympoColors.darkBadText : OlympoColors.lightBadText;
    final badSoft =
        isDark ? OlympoColors.darkBadSoft : OlympoColors.lightBadSoft;

    final amount = pago.moneda == 'USD'
        ? formatUsd(pago.monto)
        : '${formatVes(pago.monto)} → ${formatUsd(pago.montoUsd)}';
    final metodo = pago.esCorreccion ? 'Corrección' : _metodoLabel(pago.metodo);
    final concepto = _conceptoPago(pago);
    final tieneOperador =
        pago.operador != null && pago.operador!.trim().isNotEmpty;

    final iconData = pago.esCorreccion
        ? Icons.undo_outlined
        : pago.anulado
            ? Icons.cancel_outlined
            : Icons.receipt_long_outlined;
    final iconColor = (pago.esCorreccion || pago.anulado) ? badText : okText;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.input),
        border: Border.all(color: cs.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(iconData, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        amount,
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: pago.esCorreccion
                              ? badText
                              : pago.anulado
                                  ? dimColor
                                  : cs.onSurface,
                          decoration: pago.anulado
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                    if (pago.anulado) ...[
                      const SizedBox(width: 8),
                      _MiniTag(
                          label: 'ANULADO', bg: badSoft, fg: badText),
                    ] else if (pago.esCorreccion) ...[
                      const SizedBox(width: 8),
                      _MiniTag(
                          label: 'CORRECCIÓN', bg: badSoft, fg: badText),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatDate(pago.fechaPago)} · $metodo'
                  '${pago.referencia != null && pago.referencia!.isNotEmpty ? ' · ${pago.referencia}' : ''}',
                  style:
                      GoogleFonts.hankenGrotesk(fontSize: 12, color: dimColor),
                ),
                if (tieneOperador) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.person_outline, size: 13, color: dimColor),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${pago.esCorreccion ? 'Anulado por' : 'Por'} ${pago.operador!.trim()}',
                          style: GoogleFonts.hankenGrotesk(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (concepto != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    concepto,
                    style: GoogleFonts.hankenGrotesk(
                      fontSize: 12,
                      color: dimColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MovimientoRow extends StatelessWidget {
  final RegistroRecepcion movimiento;
  final bool isDark;
  const _MovimientoRow({required this.movimiento, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final okText =
        isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText;
    final warnText =
        isDark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText;
    final badText =
        isDark ? OlympoColors.darkBadText : OlympoColors.lightBadText;

    final (icon, iconColor) = switch (movimiento.accion) {
      'cobrar' => (Icons.payments_outlined, okText),
      'anular_pago' => (Icons.undo_outlined, badText),
      'alta' => (Icons.person_add_outlined, okText),
      'actualizar' => (Icons.edit_note_outlined, dimColor),
      'cambiar_plan' => (Icons.autorenew_outlined, warnText),
      'autorizar' => (Icons.verified_user_outlined, warnText),
      'dejar_pasar' => (Icons.door_front_door_outlined, warnText),
      _ => (Icons.history, dimColor),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.input),
        border: Border.all(color: cs.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        movimiento.accionLabel,
                        style: GoogleFonts.hankenGrotesk(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatDateTime(movimiento.createdAt),
                      style: GoogleFonts.jetBrainsMono(
                          fontSize: 11, color: muteColor),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.person_outline, size: 13, color: dimColor),
                    const SizedBox(width: 4),
                    Text(
                      movimiento.operadorNombre,
                      style: GoogleFonts.hankenGrotesk(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                  ],
                ),
                if (movimiento.detalle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    movimiento.detalle,
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 12, color: dimColor),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  const _MiniTag({required this.label, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(OlympoRadius.tag),
      ),
      child: Text(
        label,
        style: GoogleFonts.jetBrainsMono(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

String? _conceptoPago(Pago pago) {
  var texto = pago.observaciones?.trim() ?? '';
  if (texto.isEmpty) return null;

  // Quita el sufijo "— por <operador>" cuando el operador ya se muestra aparte.
  if (pago.operador != null && pago.operador!.trim().isNotEmpty) {
    const marker = '— por ';
    final idx = texto.lastIndexOf(marker);
    if (idx != -1) {
      texto = texto.substring(0, idx).trim();
    }
  }

  // Simplifica "Anula el pago <uuid> — <motivo>" para lectura en ficha.
  final anulaMatch =
      RegExp(r'^Anula el pago [0-9a-fA-F-]+(?:\s*—\s*(.*))?$')
          .firstMatch(texto);
  if (anulaMatch != null) {
    final motivo = anulaMatch.group(1)?.trim() ?? '';
    return motivo.isEmpty ? 'Anulación de pago' : 'Anulación · $motivo';
  }

  return texto.isEmpty ? null : texto;
}

String _metodoLabel(String metodo) => switch (metodo) {
      'efectivo' => 'Efectivo',
      'transferencia' => 'Transferencia',
      'pago_movil' => 'Pago móvil',
      _ => 'Otro',
    };
