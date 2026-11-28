import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_olympo/core/date_ranges.dart';
import 'package:gym_olympo/features/asistencia/agrupar.dart';
import 'package:gym_olympo/features/asistencia/asistencia_screen.dart';
import 'package:gym_olympo/features/asistencia/reporte_excel.dart';
import 'package:gym_olympo/features/asistencia/reporte_pdf.dart';
import 'package:gym_olympo/models/asistencia.dart';
import 'package:gym_olympo/providers/asistencia_provider.dart';
import 'package:intl/date_symbol_data_local.dart';

Asistencia _asistencia({
  required DateTime hora,
  String nombre = 'Ana Pérez',
  int? membresia = 12,
  String? cedula = 'V-20123456',
  String? plan = 'Mensual',
  String metodo = 'qr',
  String motivo = 'Acceso permitido',
}) {
  return Asistencia(
    hora: hora,
    clienteId: 'c-$membresia',
    numeroMembresia: membresia,
    nombre: nombre,
    cedula: cedula,
    plan: plan,
    metodo: metodo,
    motivo: motivo,
    estado: clasificarEstadoPago(metodo, motivo),
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('clasificarEstadoPago', () {
    test('clasifica solvente y exento correctamente', () {
      expect(
        clasificarEstadoPago('qr', 'Acceso permitido'),
        EstadoPago.solvente,
      );
      expect(
        clasificarEstadoPago('cedula', 'Acceso permitido — exento de pago'),
        EstadoPago.exento,
      );
    });

    test('distingue recepción al día vs debiendo o sin período', () {
      expect(
        clasificarEstadoPago('recepcion', 'Dejado pasar por Ana — anti-passback'),
        EstadoPago.autorizado,
      );
      expect(
        clasificarEstadoPago('recepcion', 'Autorizado por Ana — queda debiendo'),
        EstadoPago.noSolvente,
      );
      expect(
        clasificarEstadoPago(
          'recepcion',
          'Dejado pasar por Ana — sin vigencia · se le registró el período',
        ),
        EstadoPago.noSolvente,
      );
    });

    test('motivos desconocidos caen en otro y conservan el texto', () {
      final a = _asistencia(
        hora: DateTime(2026, 8, 12, 7, 0),
        metodo: 'qr',
        motivo: 'Motivo nuevo en puerta',
      );
      expect(a.estado, EstadoPago.otro);
      expect(a.estadoTexto, 'Motivo nuevo en puerta');
    });
  });

  group('aHoraVenezuela y turnos', () {
    test('convierte UTC a hora de Venezuela incluso cruzando medianoche', () {
      final ve = aHoraVenezuela(DateTime.utc(2026, 8, 12, 3, 30));
      expect(ve, DateTime(2026, 8, 11, 23, 30));
    });

    test('corta mañana/tarde a las 12:00', () {
      expect(turnoDe(DateTime(2026, 8, 12, 11, 59)), Turno.manana);
      expect(turnoDe(DateTime(2026, 8, 12, 12, 0)), Turno.tarde);
    });
  });

  group('planDelDia', () {
    final subs = <InicioPlan>[
      (inicio: DateTime(2026, 8, 1), plan: 'Semanal'),
      (inicio: DateTime(2026, 8, 15), plan: 'Mensual'),
    ];

    test('elige el plan vigente el día del acceso aunque haya renovado después',
        () {
      expect(planDelDia(subs, DateTime(2026, 8, 12)), 'Semanal');
      expect(planDelDia(subs, DateTime(2026, 8, 15)), 'Mensual');
      expect(planDelDia(subs, DateTime(2026, 8, 20)), 'Mensual');
    });

    test('si todas las suscripciones empiezan después, usa la más antigua', () {
      expect(planDelDia(subs, DateTime(2026, 7, 29)), 'Semanal');
      expect(planDelDia(const [], DateTime(2026, 8, 12)), isNull);
    });
  });

  group('agruparPorDiaYTurno', () {
    test('ordena cronológicamente por día y turno e incluye días solo con rechazos',
        () {
      final dias = agruparPorDiaYTurno(
        [
          _asistencia(hora: DateTime(2026, 8, 12, 17, 10), nombre: 'Segundo tarde'),
          _asistencia(hora: DateTime(2026, 8, 12, 6, 30), nombre: 'Primero mañana'),
          _asistencia(hora: DateTime(2026, 8, 12, 16, 5), nombre: 'Primero tarde'),
        ],
        rechazosPorDia: {
          DateTime(2026, 8, 12): 2,
          DateTime(2026, 8, 13): 4,
        },
      );

      expect(dias, hasLength(2));
      expect(dias[0].dia, DateTime(2026, 8, 12));
      expect(dias[0].manana.filas.map((f) => f.nombre), ['Primero mañana']);
      expect(
        dias[0].tarde.filas.map((f) => f.nombre),
        ['Primero tarde', 'Segundo tarde'],
      );
      expect(dias[0].rechazos, 2);

      expect(dias[1].dia, DateTime(2026, 8, 13));
      expect(dias[1].total, 0);
      expect(dias[1].rechazos, 4);
    });
  });

  group('exportadores', () {
    final rango = (desde: DateTime(2026, 8, 12), hasta: DateTime(2026, 8, 12));
    final reporte = ReporteAsistencia(
      rango: rango,
      dias: agruparPorDiaYTurno(
        [
          _asistencia(
            hora: DateTime(2026, 8, 12, 6, 15),
            nombre: 'Luis & María <Test>',
            plan: 'Semanal',
            metodo: 'recepcion',
            motivo: 'Autorizado por Admin — queda debiendo',
          ),
          _asistencia(
            hora: DateTime(2026, 8, 12, 17, 0),
            nombre: 'Carlos Ruiz',
            plan: 'Mensual',
          ),
        ],
        rechazosPorDia: {DateTime(2026, 8, 12): 3},
      ),
    );

    test('construirReporteExcel genera un .xlsx válido con Mañana, Tarde y Resumen',
        () {
      final bytes = construirReporteExcel(reporte);
      final archive = ZipDecoder().decodeBytes(bytes);
      final names = archive.files.map((f) => f.name).toSet();

      expect(names, containsAll([
        '[Content_Types].xml',
        '_rels/.rels',
        'xl/workbook.xml',
        'xl/_rels/workbook.xml.rels',
        'xl/styles.xml',
        'xl/worksheets/sheet1.xml',
        'xl/worksheets/sheet2.xml',
        'xl/worksheets/sheet3.xml',
      ]));

      final workbook = utf8.decode(archive.findFile('xl/workbook.xml')!.content);
      expect(workbook, contains('name="Mañana"'));
      expect(workbook, contains('name="Tarde"'));
      expect(workbook, contains('name="Resumen"'));

      final sheet1 =
          utf8.decode(archive.findFile('xl/worksheets/sheet1.xml')!.content);
      expect(sheet1, contains('Luis &amp; María &lt;Test&gt;'));
      expect(sheet1, contains('No solvente'));

      final sheet3 =
          utf8.decode(archive.findFile('xl/worksheets/sheet3.xml')!.content);
      expect(sheet3, contains('TOTAL'));
    });

    test('construirReportePdf genera un PDF válido incluso con guiones largos',
        () async {
      final logo = File('assets/images/olympo_logo_black.png').readAsBytesSync();
      final bytes = await construirReportePdf(
        reporte,
        logoBytes: logo,
        emitidoEn: DateTime.utc(2026, 8, 12, 22, 0),
      );
      expect(bytes.length, greaterThan(100));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });
  });

  group('AsistenciaScreen', () {
    testWidgets('muestra tabs, aviso de 30 min, turnos y conteo de rechazos',
        (tester) async {
      final hoy = DateUtils.dateOnly(DateTime.now());
      final reporte = ReporteAsistencia(
        rango: rangoDia(hoy),
        dias: agruparPorDiaYTurno(
          [
            _asistencia(
              hora: DateTime(hoy.year, hoy.month, hoy.day, 6, 45),
              nombre: 'Elena Gómez',
            ),
            _asistencia(
              hora: DateTime(hoy.year, hoy.month, hoy.day, 17, 15),
              nombre: 'Pedro Díaz',
              metodo: 'recepcion',
              motivo: 'Autorizado por Admin — queda debiendo',
            ),
          ],
          rechazosPorDia: {hoy: 2},
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            asistenciaProvider.overrideWith((_, _) async => reporte),
          ],
          child: const MaterialApp(home: AsistenciaScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Día'), findsOneWidget);
      expect(find.text('Semana'), findsOneWidget);
      expect(find.text('Rango'), findsOneWidget);
      expect(
        find.text('Los datos de la puerta llegan cada 30 min'),
        findsOneWidget,
      );
      expect(find.text('PDF'), findsOneWidget);
      expect(find.text('Excel'), findsOneWidget);
      expect(find.text('MAÑANA (1)'), findsOneWidget);
      expect(find.text('TARDE (1)'), findsOneWidget);
      expect(find.text('Elena Gómez'), findsOneWidget);
      expect(find.text('Pedro Díaz'), findsOneWidget);
      expect(find.text('Solvente'), findsOneWidget);
      expect(find.text('No solvente'), findsOneWidget);
      expect(find.text('Rechazados en la puerta: 2'), findsOneWidget);
    });
  });
}
