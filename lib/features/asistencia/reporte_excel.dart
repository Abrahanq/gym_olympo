import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/date_ranges.dart';
import '../../core/formatters.dart';
import '../../models/asistencia.dart';
import 'agrupar.dart';

/// Construye el archivo `.xlsx` en memoria y lo comparte (Android: selector de
/// apps como WhatsApp/Drive; Web: descarga directa si el navegador no soporta
/// Web Share para archivos).
Future<void> compartirExcel(ReporteAsistencia reporte) async {
  final bytes = construirReporteExcel(reporte);
  final nombre = 'asistencia_olympo_${_slugRango(reporte.rango)}.xlsx';
  final periodo = labelRango(reporte.rango.desde, reporte.rango.hasta);

  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          bytes,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          name: nombre,
        ),
      ],
      fileNameOverrides: [nombre],
      text: 'Reporte de asistencia GYM OLYMPO ($periodo)',
      downloadFallbackEnabled: true,
    ),
  );
}

/// Arma el `.xlsx` a mano usando `archive` (sin el paquete `excel`, que exige
/// `archive ^3` incompatible con `archive ^4` usado en el proyecto).
///
/// Incluye tres hojas: `Mañana`, `Tarde` y `Resumen`.
Uint8List construirReporteExcel(ReporteAsistencia reporte) {
  final filasManana = _filasTurno(reporte, (d) => d.manana.filas);
  final filasTarde = _filasTurno(reporte, (d) => d.tarde.filas);
  final filasResumen = _filasResumen(reporte);

  final archive = Archive()
    ..addFile(ArchiveFile.string('[Content_Types].xml', _contentTypesXml))
    ..addFile(ArchiveFile.string('_rels/.rels', _rootRelsXml))
    ..addFile(ArchiveFile.string('xl/workbook.xml', _workbookXml))
    ..addFile(ArchiveFile.string('xl/_rels/workbook.xml.rels', _workbookRelsXml))
    ..addFile(ArchiveFile.string('xl/styles.xml', _stylesXml))
    ..addFile(ArchiveFile.string(
      'xl/worksheets/sheet1.xml',
      _buildSheetXml(filasManana, _anchosTurno),
    ))
    ..addFile(ArchiveFile.string(
      'xl/worksheets/sheet2.xml',
      _buildSheetXml(filasTarde, _anchosTurno),
    ))
    ..addFile(ArchiveFile.string(
      'xl/worksheets/sheet3.xml',
      _buildSheetXml(filasResumen, _anchosResumen),
    ));

  return Uint8List.fromList(ZipEncoder().encodeBytes(archive));
}

const _anchosTurno = [13.0, 9.0, 14.0, 28.0, 15.0, 16.0, 24.0, 34.0];
const _anchosResumen = [13.0, 10.0, 10.0, 15.0, 11.0, 10.0, 13.0, 13.0, 10.0, 12.0];

List<List<Object?>> _filasTurno(
  ReporteAsistencia reporte,
  List<Asistencia> Function(DiaAsistencia) selector,
) {
  final rows = <List<Object?>>[
    [
      'Fecha',
      'Hora',
      'N° Membresía',
      'Socio',
      'Cédula',
      'Plan',
      'Estado de pago',
      'Detalle',
    ],
  ];

  for (final d in reporte.dias) {
    final fecha = formatDate(d.dia);
    for (final a in selector(d)) {
      rows.add([
        fecha,
        formatTime(a.hora),
        a.numeroMembresia,
        a.nombre,
        a.cedula ?? '',
        a.plan ?? 'Sin plan',
        a.estado.label,
        a.motivo,
      ]);
    }
  }
  return rows;
}

List<List<Object?>> _filasResumen(ReporteAsistencia reporte) {
  final rows = <List<Object?>>[
    [
      'Fecha',
      'Mañana',
      'Tarde',
      'Total entradas',
      'Solventes',
      'Exentos',
      'Autorizados',
      'No solventes',
      'Otros',
      'Rechazados',
    ],
  ];

  var sumManana = 0;
  var sumTarde = 0;
  var sumSolvente = 0;
  var sumExento = 0;
  var sumAutorizado = 0;
  var sumNoSolvente = 0;
  var sumOtro = 0;
  var sumRechazos = 0;

  for (final d in reporte.dias) {
    final manana = d.manana.filas.length;
    final tarde = d.tarde.filas.length;
    final solventes =
        d.manana.cuenta(EstadoPago.solvente) + d.tarde.cuenta(EstadoPago.solvente);
    final exentos =
        d.manana.cuenta(EstadoPago.exento) + d.tarde.cuenta(EstadoPago.exento);
    final autorizados = d.manana.cuenta(EstadoPago.autorizado) +
        d.tarde.cuenta(EstadoPago.autorizado);
    final noSolventes = d.manana.cuenta(EstadoPago.noSolvente) +
        d.tarde.cuenta(EstadoPago.noSolvente);
    final otros =
        d.manana.cuenta(EstadoPago.otro) + d.tarde.cuenta(EstadoPago.otro);

    sumManana += manana;
    sumTarde += tarde;
    sumSolvente += solventes;
    sumExento += exentos;
    sumAutorizado += autorizados;
    sumNoSolvente += noSolventes;
    sumOtro += otros;
    sumRechazos += d.rechazos;

    rows.add([
      formatDate(d.dia),
      manana,
      tarde,
      d.total,
      solventes,
      exentos,
      autorizados,
      noSolventes,
      otros,
      d.rechazos,
    ]);
  }

  if (reporte.dias.isNotEmpty) {
    rows.add([
      'TOTAL',
      sumManana,
      sumTarde,
      sumManana + sumTarde,
      sumSolvente,
      sumExento,
      sumAutorizado,
      sumNoSolvente,
      sumOtro,
      sumRechazos,
    ]);
  }

  return rows;
}

String _buildSheetXml(List<List<Object?>> rows, List<double> widths) {
  final buf = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write(
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
    ..write('<cols>');

  for (var i = 0; i < widths.length; i++) {
    final col = i + 1;
    buf.write(
        '<col min="$col" max="$col" width="${widths[i]}" customWidth="1"/>');
  }
  buf.write('</cols><sheetData>');

  for (var r = 0; r < rows.length; r++) {
    final rowNum = r + 1;
    final style = r == 0 ? 1 : 0;
    buf.write('<row r="$rowNum">');
    final row = rows[r];
    for (var c = 0; c < row.length; c++) {
      final val = row[c];
      if (val == null) continue;
      final ref = '${_colName(c)}$rowNum';
      if (val is num) {
        buf.write('<c r="$ref" s="$style"><v>$val</v></c>');
      } else {
        final escaped = _escapeXml(val.toString());
        buf.write(
            '<c r="$ref" s="$style" t="inlineStr"><is><t>$escaped</t></is></c>');
      }
    }
    buf.write('</row>');
  }

  buf.write('</sheetData></worksheet>');
  return buf.toString();
}

String _colName(int index) {
  var n = index + 1;
  var name = '';
  while (n > 0) {
    final rem = (n - 1) % 26;
    name = String.fromCharCode(65 + rem) + name;
    n = (n - 1) ~/ 26;
  }
  return name;
}

String _escapeXml(String raw) {
  final buf = StringBuffer();
  for (final rune in raw.runes) {
    // Filtra caracteres de control inválidos en XML 1.0.
    if (rune < 0x20 && rune != 0x09 && rune != 0x0A && rune != 0x0D) continue;
    switch (rune) {
      case 0x26:
        buf.write('&amp;');
      case 0x3C:
        buf.write('&lt;');
      case 0x3E:
        buf.write('&gt;');
      case 0x22:
        buf.write('&quot;');
      case 0x27:
        buf.write('&apos;');
      default:
        buf.writeCharCode(rune);
    }
  }
  return buf.toString();
}

String _slugRango(Rango r) {
  String iso(DateTime d) => d.toIso8601String().substring(0, 10);
  final a = iso(r.desde);
  final b = iso(r.hasta);
  return a == b ? a : '${a}_a_$b';
}

const _contentTypesXml =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
    '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
    '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    '<Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    '<Override PartName="/xl/worksheets/sheet3.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    '</Types>';

const _rootRelsXml =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
    '</Relationships>';

const _workbookXml =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
    '<sheets>'
    '<sheet name="Mañana" sheetId="1" r:id="rId1"/>'
    '<sheet name="Tarde" sheetId="2" r:id="rId2"/>'
    '<sheet name="Resumen" sheetId="3" r:id="rId3"/>'
    '</sheets>'
    '</workbook>';

const _workbookRelsXml =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/>'
    '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet3.xml"/>'
    '<Relationship Id="rId4" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
    '</Relationships>';

const _stylesXml =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<fonts count="2">'
    '<font><sz val="11"/><name val="Calibri"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/></font>'
    '</fonts>'
    '<fills count="3">'
    '<fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFECECEC"/></patternFill></fill>'
    '</fills>'
    '<borders count="2">'
    '<border><left/><right/><top/><bottom/><diagonal/></border>'
    '<border><left/><right/><top/><bottom style="thin"><color rgb="FFBDBDBD"/></bottom><diagonal/></border>'
    '</borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="2">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
    '</styleSheet>';
