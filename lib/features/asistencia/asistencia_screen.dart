import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/date_ranges.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/asistencia.dart';
import '../../providers/asistencia_provider.dart';
import '../caja/resumen_periodo.dart';
import 'agrupar.dart';
import 'reporte_excel.dart';
import 'reporte_pdf.dart';

final _diaTituloFormat = DateFormat("EEEE d 'de' MMMM y", 'es');

class AsistenciaScreen extends ConsumerStatefulWidget {
  const AsistenciaScreen({super.key});

  @override
  ConsumerState<AsistenciaScreen> createState() => _AsistenciaScreenState();
}

class _AsistenciaScreenState extends ConsumerState<AsistenciaScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late DateTime _dia;
  late DateTime _refSemana;
  late Rango _rangoCustom;

  bool _exportandoPdf = false;
  bool _exportandoExcel = false;

  @override
  void initState() {
    super.initState();
    final hoy = DateUtils.dateOnly(DateTime.now());
    _dia = hoy;
    _refSemana = hoy;
    _rangoCustom = rangoSemana(hoy);
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(() {
        if (!_tabController.indexIsChanging) setState(() {});
      });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Rango get _rangoActual => switch (_tabController.index) {
        0 => (desde: _dia, hasta: _dia),
        1 => rangoSemana(_refSemana),
        _ => _rangoCustom,
      };

  @override
  Widget build(BuildContext context) {
    final rango = _rangoActual;
    final reporteAsync = ref.watch(asistenciaProvider(rango));
    final isMobile = MediaQuery.sizeOf(context).width < 768;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pad = EdgeInsets.all(isMobile ? 16.0 : 24.0);

    final reporte = reporteAsync.valueOrNull;
    final puedeExportar = reporte != null &&
        reporte.dias.isNotEmpty &&
        !_exportandoPdf &&
        !_exportandoExcel;

    return Scaffold(
      appBar: AppBar(
        title: Text('Asistencia',
            style: GoogleFonts.archivo(fontWeight: FontWeight.w800)),
        leading: BackButton(onPressed: () => context.go('/dashboard')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
            onPressed: () => ref.invalidate(asistenciaProvider(rango)),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelStyle: GoogleFonts.hankenGrotesk(fontWeight: FontWeight.w700),
          tabs: const [
            Tab(text: 'Día'),
            Tab(text: 'Semana'),
            Tab(text: 'Rango'),
          ],
        ),
      ),
      body: Column(
        children: [
          _ControlsHeader(
            tabIndex: _tabController.index,
            dia: _dia,
            rango: rango,
            isDark: isDark,
            padding: EdgeInsets.fromLTRB(
                pad.left, isMobile ? 12 : 16, pad.right, 10),
            onPrevDia: () =>
                setState(() => _dia = _dia.subtract(const Duration(days: 1))),
            onNextDia: () =>
                setState(() => _dia = _dia.add(const Duration(days: 1))),
            onHoy: () =>
                setState(() => _dia = DateUtils.dateOnly(DateTime.now())),
            onPickDia: _pickDia,
            onPrevSemana: () => setState(
                () => _refSemana = _refSemana.subtract(const Duration(days: 7))),
            onNextSemana: () => setState(
                () => _refSemana = _refSemana.add(const Duration(days: 7))),
            onPickRango: _pickRango,
            puedeExportar: puedeExportar,
            exportandoPdf: _exportandoPdf,
            exportandoExcel: _exportandoExcel,
            onExportPdf: reporte == null ? null : () => _exportPdf(reporte),
            onExportExcel:
                reporte == null ? null : () => _exportExcel(reporte),
          ),
          Expanded(
            child: reporteAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: pad,
                  child: Text('Error al cargar la asistencia: $e',
                      textAlign: TextAlign.center),
                ),
              ),
              data: (data) => _ReporteBody(
                reporte: data,
                padding: EdgeInsets.fromLTRB(pad.left, 8, pad.right, pad.bottom),
                isDark: isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDia() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _dia,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (elegida != null) {
      setState(() => _dia = DateUtils.dateOnly(elegida));
    }
  }

  Future<void> _pickRango() async {
    final elegido = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(
        start: _rangoCustom.desde,
        end: _rangoCustom.hasta,
      ),
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (elegido != null) {
      setState(() {
        _rangoCustom = (
          desde: DateUtils.dateOnly(elegido.start),
          hasta: DateUtils.dateOnly(elegido.end),
        );
      });
    }
  }

  Future<void> _exportPdf(ReporteAsistencia reporte) async {
    setState(() => _exportandoPdf = true);
    try {
      await imprimirOCompartirPdf(reporte);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo generar el PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportandoPdf = false);
    }
  }

  Future<void> _exportExcel(ReporteAsistencia reporte) async {
    setState(() => _exportandoExcel = true);
    try {
      await compartirExcel(reporte);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo generar el Excel: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportandoExcel = false);
    }
  }
}

// ── Cabecera de período, aviso y botones de exportación ───────────────────────

class _ControlsHeader extends StatelessWidget {
  final int tabIndex;
  final DateTime dia;
  final Rango rango;
  final bool isDark;
  final EdgeInsets padding;
  final VoidCallback onPrevDia;
  final VoidCallback onNextDia;
  final VoidCallback onHoy;
  final VoidCallback onPickDia;
  final VoidCallback onPrevSemana;
  final VoidCallback onNextSemana;
  final VoidCallback onPickRango;
  final bool puedeExportar;
  final bool exportandoPdf;
  final bool exportandoExcel;
  final VoidCallback? onExportPdf;
  final VoidCallback? onExportExcel;

  const _ControlsHeader({
    required this.tabIndex,
    required this.dia,
    required this.rango,
    required this.isDark,
    required this.padding,
    required this.onPrevDia,
    required this.onNextDia,
    required this.onHoy,
    required this.onPickDia,
    required this.onPrevSemana,
    required this.onNextSemana,
    required this.onPickRango,
    required this.puedeExportar,
    required this.exportandoPdf,
    required this.exportandoExcel,
    required this.onExportPdf,
    required this.onExportExcel,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mute = isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final hoy = DateUtils.dateOnly(DateTime.now());
    final esHoy = DateUtils.isSameDay(dia, hoy);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(bottom: BorderSide(color: cs.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (tabIndex == 0) ...[
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Día anterior',
                  onPressed: onPrevDia,
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onPickDia,
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(labelRango(dia, dia)),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(42),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Día siguiente',
                  onPressed: onNextDia,
                ),
                if (!esHoy) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: onHoy,
                    child: const Text('Hoy'),
                  ),
                ],
              ] else if (tabIndex == 1) ...[
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Semana anterior',
                  onPressed: onPrevSemana,
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      labelRango(rango.desde, rango.hasta),
                      style: GoogleFonts.jetBrainsMono(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Semana siguiente',
                  onPressed: onNextSemana,
                ),
              ] else ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onPickRango,
                    icon: const Icon(Icons.date_range_outlined, size: 17),
                    label: Text(labelRango(rango.desde, rango.hasta)),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(42),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: puedeExportar ? onExportPdf : null,
                  icon: exportandoPdf
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('PDF'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: puedeExportar ? onExportExcel : null,
                  icon: exportandoExcel
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.table_chart_outlined, size: 18),
                  label: const Text('Excel'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.sync_outlined, size: 13, color: mute),
              const SizedBox(width: 6),
              Text(
                'Los datos de la puerta llegan cada 30 min',
                style: GoogleFonts.hankenGrotesk(fontSize: 12, color: mute),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Cuerpo del reporte ────────────────────────────────────────────────────────

class _ReporteBody extends StatelessWidget {
  final ReporteAsistencia reporte;
  final EdgeInsets padding;
  final bool isDark;

  const _ReporteBody({
    required this.reporte,
    required this.padding,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final totalManana =
        reporte.dias.fold<int>(0, (s, d) => s + d.manana.filas.length);
    final totalTarde =
        reporte.dias.fold<int>(0, (s, d) => s + d.tarde.filas.length);

    return ListView(
      padding: padding,
      children: [
        _ResumenPeriodoCard(
          reporte: reporte,
          totalManana: totalManana,
          totalTarde: totalTarde,
          isDark: isDark,
        ),
        const SizedBox(height: 16),
        if (reporte.dias.isEmpty)
          const EmptyState(
            mensaje: 'No se registraron accesos en este período.',
            icono: Icons.how_to_reg_outlined,
          )
        else
          for (final d in reporte.dias) ...[
            _DiaCard(dia: d, isDark: isDark),
            const SizedBox(height: 16),
          ],
      ],
    );
  }
}

class _ResumenPeriodoCard extends StatelessWidget {
  final ReporteAsistencia reporte;
  final int totalManana;
  final int totalTarde;
  final bool isDark;

  const _ResumenPeriodoCard({
    required this.reporte,
    required this.totalManana,
    required this.totalTarde,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dim = isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final mute = isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final accentText =
        isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText;
    final warnText =
        isDark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        border: Border.all(color: cs.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'RESUMEN DEL PERÍODO',
                style: GoogleFonts.hankenGrotesk(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    letterSpacing: .06,
                    color: dim),
              ),
              Text(
                labelRango(reporte.rango.desde, reporte.rango.hasta),
                style: GoogleFonts.jetBrainsMono(fontSize: 11, color: mute),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SummaryRow('Entradas en la mañana', '$totalManana'),
          SummaryRow('Entradas en la tarde', '$totalTarde'),
          Divider(color: cs.outline, height: 20),
          SummaryRow('Total de entradas', '${reporte.total}',
              bold: true, accentColor: accentText),
          SummaryRow(
            'Rechazados en la puerta',
            '${reporte.rechazos}',
            accentColor: reporte.rechazos > 0 ? warnText : null,
          ),
        ],
      ),
    );
  }
}

class _DiaCard extends StatelessWidget {
  final DiaAsistencia dia;
  final bool isDark;

  const _DiaCard({required this.dia, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dim = isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final warnText =
        isDark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText;
    final tituloRaw = _diaTituloFormat.format(dia.dia);
    final titulo = tituloRaw.isEmpty
        ? tituloRaw
        : '${tituloRaw[0].toUpperCase()}${tituloRaw.substring(1)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                titulo,
                style: GoogleFonts.archivo(
                    fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${dia.total} ${dia.total == 1 ? 'entrada' : 'entradas'}',
              style: GoogleFonts.jetBrainsMono(fontSize: 12, color: dim),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _TurnoSection(
          bloque: dia.manana,
          icono: Icons.wb_sunny_outlined,
          isDark: isDark,
        ),
        const SizedBox(height: 12),
        _TurnoSection(
          bloque: dia.tarde,
          icono: Icons.nightlight_round,
          isDark: isDark,
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(OlympoRadius.input),
            border: Border.all(color: cs.outline),
          ),
          child: Row(
            children: [
              Icon(
                Icons.block_outlined,
                size: 16,
                color: dia.rechazos > 0 ? warnText : dim,
              ),
              const SizedBox(width: 8),
              Text(
                'Rechazados en la puerta: ${dia.rechazos}',
                style: GoogleFonts.hankenGrotesk(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: dia.rechazos > 0 ? warnText : dim,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TurnoSection extends StatelessWidget {
  final BloqueAsistencia bloque;
  final IconData icono;
  final bool isDark;

  const _TurnoSection({
    required this.bloque,
    required this.icono,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final dim = isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final mute = isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icono, size: 16, color: dim),
            const SizedBox(width: 6),
            SectionLabel(
                '${bloque.turno.label.toUpperCase()} (${bloque.filas.length})'),
          ],
        ),
        const SizedBox(height: 6),
        if (bloque.filas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Text(
              'Sin entradas en la ${bloque.turno.label.toLowerCase()}.',
              style: GoogleFonts.hankenGrotesk(
                  fontSize: 13, color: mute, fontStyle: FontStyle.italic),
            ),
          )
        else
          for (final a in bloque.filas) _AsistenciaRow(a: a, isDark: isDark),
      ],
    );
  }
}

class _AsistenciaRow extends StatelessWidget {
  final Asistencia a;
  final bool isDark;

  const _AsistenciaRow({required this.a, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dim = isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final mute = isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;

    final metaPartes = <String>[
      if (a.numeroMembresia != null) '#${a.numeroMembresia}',
      if (a.cedula != null && a.cedula!.isNotEmpty) 'C.I. ${a.cedula}',
      a.plan ?? 'Sin plan',
    ];

    final mostrarMotivo = a.estado == EstadoPago.autorizado ||
        a.estado == EstadoPago.noSolvente ||
        a.estado == EstadoPago.otro;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(OlympoRadius.input),
        border: Border.all(color: cs.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: isDark
                  ? OlympoColors.darkSurface3
                  : OlympoColors.lightSurface3,
              borderRadius: BorderRadius.circular(OlympoRadius.tag),
            ),
            child: Text(
              formatTime(a.hora),
              style: GoogleFonts.jetBrainsMono(
                  fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.nombre,
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  metaPartes.join(' · '),
                  style: GoogleFonts.hankenGrotesk(fontSize: 12, color: dim),
                ),
                if (mostrarMotivo && a.motivo.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    a.motivo,
                    style: GoogleFonts.hankenGrotesk(fontSize: 11.5, color: mute),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _EstadoChip(estado: a.estado, isDark: isDark),
        ],
      ),
    );
  }
}

class _EstadoChip extends StatelessWidget {
  final EstadoPago estado;
  final bool isDark;

  const _EstadoChip({required this.estado, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (estado) {
      EstadoPago.solvente => (
          isDark ? OlympoColors.darkOkSoft : OlympoColors.lightOkSoft,
          isDark ? OlympoColors.darkOkText : OlympoColors.lightOkText,
        ),
      EstadoPago.exento => (
          isDark ? OlympoColors.darkPurpleSoft : const Color(0x1F7C3AED),
          isDark ? OlympoColors.darkPurpleText : const Color(0xFF6D28D9),
        ),
      EstadoPago.autorizado => (
          isDark ? OlympoColors.darkAccentSoft : OlympoColors.lightAccentSoft,
          isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText,
        ),
      EstadoPago.noSolvente => (
          isDark ? OlympoColors.darkBadSoft : OlympoColors.lightBadSoft,
          isDark ? OlympoColors.darkBadText : OlympoColors.lightBadText,
        ),
      EstadoPago.otro => (
          isDark ? OlympoColors.darkWarnSoft : OlympoColors.lightWarnSoft,
          isDark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(OlympoRadius.chip),
      ),
      child: Text(
        estado.label,
        style: GoogleFonts.hankenGrotesk(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
