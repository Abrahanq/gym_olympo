import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_olympo/core/date_ranges.dart';
import 'package:gym_olympo/features/caja/cierre_caja_screen.dart';
import 'package:gym_olympo/models/pago.dart';
import 'package:gym_olympo/models/resumen_caja.dart';
import 'package:gym_olympo/providers/caja_provider.dart';
import 'package:intl/date_symbol_data_local.dart';

Pago _pago({
  required String moneda,
  required double monto,
  required double montoUsd,
  String metodo = 'efectivo',
  DateTime? fecha,
  String? cierreCajaId,
}) {
  final f = fecha ?? DateTime(2026, 8, 12);
  return Pago(
    id: 'p-$monto-$metodo-${f.day}',
    clienteId: 'c1',
    fechaPago: f,
    moneda: moneda,
    monto: monto,
    tasaCambio: moneda == 'VES' ? 40 : null,
    montoUsd: montoUsd,
    metodo: metodo,
    cierreCajaId: cierreCajaId,
    createdAt: f,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('rangos', () {
    test('rangoSemana va de lunes a domingo y descarta la hora', () {
      // 2026-08-12 es miércoles.
      final r = rangoSemana(DateTime(2026, 8, 12, 21, 45));
      expect(r.desde, DateTime(2026, 8, 10));
      expect(r.hasta, DateTime(2026, 8, 16));
    });

    test('rangoSemana sobre un lunes y un domingo no se desborda', () {
      expect(rangoSemana(DateTime(2026, 8, 10)).desde, DateTime(2026, 8, 10));
      expect(rangoSemana(DateTime(2026, 8, 16)).hasta, DateTime(2026, 8, 16));
    });

    test('rangoMes cubre el mes calendario completo', () {
      final r = rangoMes(DateTime(2026, 2, 17));
      expect(r.desde, DateTime(2026, 2, 1));
      expect(r.hasta, DateTime(2026, 2, 28));
    });

    test('rangoDia es un solo día sin hora', () {
      final r = rangoDia(DateTime(2026, 8, 12, 23, 59));
      expect(r.desde, DateTime(2026, 8, 12));
      expect(r.hasta, DateTime(2026, 8, 12));
    });

    test('labelRango omite el mes repetido y colapsa el día único', () {
      expect(labelRango(DateTime(2026, 8, 10), DateTime(2026, 8, 16)),
          contains('10 – 16'));
      expect(labelRango(DateTime(2026, 8, 12), DateTime(2026, 8, 12)),
          isNot(contains('–')));
    });
  });

  group('ResumenCaja', () {
    test('separa USD y Bs, consolida en USD y agrupa por método', () {
      final resumen = ResumenCaja.fromPagos([
        _pago(moneda: 'USD', monto: 20, montoUsd: 20),
        _pago(moneda: 'USD', monto: 15, montoUsd: 15, metodo: 'transferencia'),
        _pago(moneda: 'VES', monto: 400, montoUsd: 10, metodo: 'pago_movil'),
        _pago(moneda: 'VES', monto: 200, montoUsd: 5),
      ]);

      expect(resumen.totalUsd, 35);
      expect(resumen.totalVes, 600);
      expect(resumen.totalConsolidadoUsd, 50);
      expect(resumen.cantidadPagos, 4);
      expect(resumen.porMetodo['efectivo'], (usd: 25.0, cantidad: 2));
      expect(resumen.porMetodo['transferencia'], (usd: 15.0, cantidad: 1));
      expect(resumen.porMetodo['pago_movil'], (usd: 10.0, cantidad: 1));
      expect(resumen.porMetodo.containsKey('otro'), isFalse);
    });

    test('una lista vacía da todo en cero', () {
      final resumen = ResumenCaja.fromPagos([]);
      expect(resumen.totalConsolidadoUsd, 0);
      expect(resumen.cantidadPagos, 0);
      expect(resumen.porMetodo, isEmpty);
    });
  });

  group('CierreCajaScreen', () {
    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pagosHoyProvider.overrideWith((_) async => [
                  _pago(moneda: 'USD', monto: 20, montoUsd: 20),
                ]),
            pagosSemanaProvider.overrideWith((_) async => [
                  _pago(moneda: 'USD', monto: 20, montoUsd: 20),
                  _pago(
                      moneda: 'VES',
                      monto: 400,
                      montoUsd: 10,
                      metodo: 'pago_movil',
                      cierreCajaId: 'cierre-1'),
                ]),
            pagosMesProvider.overrideWith((_) async => [
                  _pago(moneda: 'USD', monto: 20, montoUsd: 20),
                  _pago(
                      moneda: 'VES',
                      monto: 400,
                      montoUsd: 10,
                      metodo: 'pago_movil',
                      cierreCajaId: 'cierre-1'),
                  _pago(
                      moneda: 'USD',
                      monto: 30,
                      montoUsd: 30,
                      metodo: 'transferencia',
                      fecha: DateTime(2026, 8, 3),
                      cierreCajaId: 'cierre-0'),
                ]),
          ],
          child: const MaterialApp(home: CierreCajaScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('muestra los tres tabs y arranca en Día', (tester) async {
      await pump(tester);

      expect(find.text('Día'), findsOneWidget);
      expect(find.text('Semana'), findsOneWidget);
      expect(find.text('Mes'), findsOneWidget);
      expect(find.text('RESUMEN DEL DÍA'), findsOneWidget);
      expect(find.text('PAGOS SIN CERRAR (1)'), findsOneWidget);
      expect(find.text('Cerrar caja del día'), findsOneWidget);
    });

    testWidgets('el tab Semana suma los pagos ya cerrados y no ofrece cierre',
        (tester) async {
      await pump(tester);
      await tester.tap(find.text('Semana'));
      await tester.pumpAndSettle();

      expect(find.text('RESUMEN DE LA SEMANA'), findsOneWidget);
      expect(find.text('PAGOS DEL PERÍODO (2)'), findsOneWidget);
      // 20 USD + 400 Bs a tasa 40 = 30 USD consolidados.
      expect(find.text('\$30,00'), findsOneWidget);
      expect(find.text('DESGLOSE POR MÉTODO'), findsOneWidget);
      expect(find.text('Cerrar caja del día'), findsNothing);
    });

    testWidgets('el tab Mes incluye los pagos de semanas anteriores',
        (tester) async {
      await pump(tester);
      await tester.tap(find.text('Mes'));
      await tester.pumpAndSettle();

      expect(find.text('RESUMEN DEL MES'), findsOneWidget);
      expect(find.text('PAGOS DEL PERÍODO (3)'), findsOneWidget);
      expect(find.text('\$60,00'), findsOneWidget);
      expect(find.text('Cerrar caja del día'), findsNothing);
    });
  });
}
