import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/date_ranges.dart';
import '../../core/formatters.dart';
import '../../models/asistencia.dart';
import 'agrupar.dart';

final _diaLargoFormat = DateFormat("EEEE d 'de' MMMM y", 'es');

const _colorTexto = PdfColor.fromInt(0xFF16181B);
const _colorDim = PdfColor.fromInt(0xFF5B616A);
const _colorBorde = PdfColor.fromInt(0xFFD8D7D0);
const _colorCabecera = PdfColor.fromInt(0xFFF0F0EB);
const _colorZebra = PdfColor.fromInt(0xFFFAF9F6);
const _colorAcento = PdfColor.fromInt(0xFF5C7C15);
const _colorWarn = PdfColor.fromInt(0xFFB85D00);
const _colorBad = PdfColor.fromInt(0xFFC23A2A);

/// Abre la vista previa del sistema (web: imprimir/guardar PDF; Android:
/// compartir/imprimir) para el [reporte].
Future<void> imprimirOCompartirPdf(ReporteAsistencia reporte) async {
  final nombre = 'asistencia_olympo_${_slugRango(reporte.rango)}.pdf';
  await Printing.layoutPdf(
    name: nombre,
    format: PdfPageFormat.a4,
    onLayout: (_) => construirReportePdf(reporte),
  );
}

/// Genera los bytes del PDF del [reporte].
///
/// Acepta [logoBytes] y [emitidoEn] opcionales para poder probar la generación
/// sin depender de `rootBundle` ni del reloj del sistema.
Future<Uint8List> construirReportePdf(
  ReporteAsistencia reporte, {
  Uint8List? logoBytes,
  DateTime? emitidoEn,
}) async {
  final logo = logoBytes ??
      (await rootBundle.load('assets/images/olympo_logo_black.png'))
          .buffer
          .asUint8List();
  final logoImage = pw.MemoryImage(logo);

  final emisionVe = aHoraVenezuela((emitidoEn ?? DateTime.now()).toUtc());
  final periodo = _pdfSafe(labelRango(reporte.rango.desde, reporte.rango.hasta));
  final emisionTxt = '${formatDate(emisionVe)} ${formatTime(emisionVe)}';

  final totalManana =
      reporte.dias.fold<int>(0, (s, d) => s + d.manana.filas.length);
  final totalTarde =
      reporte.dias.fold<int>(0, (s, d) => s + d.tarde.filas.length);

  final doc = pw.Document(
    title: 'Reporte de asistencia - GYM OLYMPO',
    author: 'GYM OLYMPO',
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 30),
      maxPages: 200,
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Image(logoImage, height: 28),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'REPORTE DE ASISTENCIA',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: _colorTexto,
                      ),
                    ),
                    pw.Text(
                      'GYM OLYMPO  ·  Período: $periodo',
                      style: const pw.TextStyle(fontSize: 9, color: _colorDim),
                    ),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Emitido: $emisionTxt (VET)',
                    style: const pw.TextStyle(fontSize: 8, color: _colorDim),
                  ),
                  if (context.pageNumber == 1)
                    pw.Text(
                      'Entradas: ${reporte.total} (M: $totalManana · T: $totalTarde) · Rechazos: ${reporte.rechazos}',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _colorTexto,
                      ),
                    ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Container(height: 1, color: _colorBorde),
          pw.SizedBox(height: 10),
        ],
      ),
      footer: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _colorBorde, width: 0.6)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'GYM OLYMPO - Control de asistencia',
              style: const pw.TextStyle(fontSize: 8, color: _colorDim),
            ),
            pw.Text(
              'Página ${context.pageNumber} de ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: _colorDim),
            ),
          ],
        ),
      ),
      build: (context) {
        if (reporte.dias.isEmpty) {
          return [
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 32),
              child: pw.Center(
                child: pw.Text(
                  'No se registraron accesos en el período seleccionado.',
                  style: const pw.TextStyle(fontSize: 10.5, color: _colorDim),
                ),
              ),
            ),
          ];
        }

        final widgets = <pw.Widget>[];
        for (var i = 0; i < reporte.dias.length; i++) {
          final d = reporte.dias[i];
          if (i > 0) widgets.add(pw.SizedBox(height: 14));
          widgets.addAll(_buildDia(d));
        }
        return widgets;
      },
    ),
  );

  return doc.save();
}

List<pw.Widget> _buildDia(DiaAsistencia d) {
  final tituloDia = _capitalizar(_pdfSafe(_diaLargoFormat.format(d.dia)));
  final widgets = <pw.Widget>[
    pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: pw.BoxDecoration(
        color: _colorCabecera,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            tituloDia,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: _colorTexto,
            ),
          ),
          pw.Text(
            'Total entradas: ${d.total}  (Mañana ${d.manana.filas.length} · Tarde ${d.tarde.filas.length})',
            style: const pw.TextStyle(fontSize: 8.5, color: _colorDim),
          ),
        ],
      ),
    ),
    pw.SizedBox(height: 6),
  ];

  for (final bloque in d.bloques) {
    widgets.add(_buildBloqueHeader(bloque));
    widgets.add(pw.SizedBox(height: 3));
    if (bloque.filas.isEmpty) {
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8, left: 4),
          child: pw.Text(
            'Sin entradas registradas en la ${bloque.turno.label.toLowerCase()}.',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontStyle: pw.FontStyle.italic,
              color: _colorDim,
            ),
          ),
        ),
      );
    } else {
      widgets.add(_buildTabla(bloque.filas));
      widgets.add(pw.SizedBox(height: 8));
    }
  }

  widgets.add(
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 2),
      child: pw.Text(
        'Rechazados en la puerta: ${d.rechazos}',
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
          color: d.rechazos > 0 ? _colorWarn : _colorDim,
        ),
      ),
    ),
  );

  return widgets;
}

pw.Widget _buildBloqueHeader(BloqueAsistencia b) {
  final desglose = _resumenEstados(b);
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        '${b.turno.label} (${b.filas.length})',
        style: pw.TextStyle(
          fontSize: 9.5,
          fontWeight: pw.FontWeight.bold,
          color: _colorTexto,
        ),
      ),
      if (desglose.isNotEmpty)
        pw.Text(
          desglose,
          style: const pw.TextStyle(fontSize: 8, color: _colorDim),
        ),
    ],
  );
}

pw.Widget _buildTabla(List<Asistencia> filas) {
  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: _colorCabecera),
      children: [
        _headerCell('Hora'),
        _headerCell('N°'),
        _headerCell('Socio'),
        _headerCell('Cédula'),
        _headerCell('Plan'),
        _headerCell('Pago'),
      ],
    ),
  ];

  for (var i = 0; i < filas.length; i++) {
    final f = filas[i];
    rows.add(
      pw.TableRow(
        decoration: i.isOdd
            ? const pw.BoxDecoration(color: _colorZebra)
            : null,
        children: [
          _cell(formatTime(f.hora), align: pw.Alignment.centerLeft),
          _cell(f.numeroMembresia?.toString() ?? '-'),
          _cell(_pdfSafe(f.nombre), bold: true),
          _cell(_pdfSafe(f.cedula ?? '-')),
          _cell(_pdfSafe(f.plan ?? 'Sin plan')),
          _cell(
            _pdfSafe(f.estadoTexto),
            color: _colorEstado(f.estado),
            bold: f.estado == EstadoPago.noSolvente,
          ),
        ],
      ),
    );
  }

  return pw.Table(
    border: pw.TableBorder.all(color: _colorBorde, width: 0.5),
    columnWidths: const {
      0: pw.FixedColumnWidth(36),
      1: pw.FixedColumnWidth(30),
      2: pw.FlexColumnWidth(2.2),
      3: pw.FixedColumnWidth(64),
      4: pw.FlexColumnWidth(1.2),
      5: pw.FlexColumnWidth(2.1),
    },
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: rows,
  );
}

pw.Widget _headerCell(String text) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: _colorTexto,
        ),
      ),
    );

pw.Widget _cell(
  String text, {
  pw.Alignment align = pw.Alignment.centerLeft,
  PdfColor color = _colorTexto,
  bool bold = false,
}) =>
    pw.Container(
      alignment: align,
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 7.8,
          color: color,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );

PdfColor _colorEstado(EstadoPago e) => switch (e) {
      EstadoPago.solvente => _colorAcento,
      EstadoPago.exento => _colorDim,
      EstadoPago.autorizado => _colorTexto,
      EstadoPago.noSolvente => _colorBad,
      EstadoPago.otro => _colorWarn,
    };

String _resumenEstados(BloqueAsistencia b) {
  if (b.filas.isEmpty) return '';
  final partes = <String>[];
  for (final e in EstadoPago.values) {
    final c = b.cuenta(e);
    if (c > 0) partes.add('${e.label}: $c');
  }
  return partes.join(' · ');
}

String _slugRango(Rango r) {
  String iso(DateTime d) => d.toIso8601String().substring(0, 10);
  final a = iso(r.desde);
  final b = iso(r.hasta);
  return a == b ? a : '${a}_a_$b';
}

String _capitalizar(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Normaliza caracteres fuera de Latin-1 para las fuentes Type1 integradas
/// de `package:pdf` (Helvetica), evitando que guiones largos (`—`/`–`) o
/// comillas tipográficas fallen al renderizar.
String _pdfSafe(String input) {
  final normalized = input
      .replaceAll('—', '-')
      .replaceAll('–', '-')
      .replaceAll('•', '·')
      .replaceAll('“', '"')
      .replaceAll('”', '"')
      .replaceAll('‘', "'")
      .replaceAll('’', "'");
  final buf = StringBuffer();
  for (final unit in normalized.runes) {
    if (unit <= 0xFF) {
      buf.writeCharCode(unit);
    } else {
      buf.write('?');
    }
  }
  return buf.toString();
}
