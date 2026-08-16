import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_olympo/features/dashboard/dashboard_screen.dart';
import 'package:gym_olympo/models/cliente_estatus.dart';
import 'package:gym_olympo/providers/caja_provider.dart';
import 'package:gym_olympo/providers/clientes_provider.dart';
import 'package:intl/date_symbol_data_local.dart';

DateTime _hoy() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

ClienteEstatus _c({
  required int membresia,
  required String nombre,
  required String tipoDuracion,
  DateTime? fechaFin,
}) =>
    ClienteEstatus(
      clienteId: 'c$membresia',
      numeroMembresia: membresia,
      nombre: nombre,
      apellido: 'Test',
      cedula: 'V-$membresia',
      telefono: '0414',
      activo: true,
      suscripcionId: fechaFin == null ? null : 's$membresia',
      plan: tipoDuracion == 'mensual' ? 'Mensual' : 'Semanal',
      tipoDuracion: tipoDuracion,
      fechaFin: fechaFin,
      pagadoUsd: 0,
      saldoUsd: 0,
      estatus: fechaFin == null ? 'Sin plan' : 'Mensual completo',
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // 2 mensuales (1 vigente, 1 vencido ayer) + 2 semanales (1 vigente, 1 sin plan)
  final clientes = [
    _c(
        membresia: 10,
        nombre: 'MensualVigente',
        tipoDuracion: 'mensual',
        fechaFin: _hoy().add(const Duration(days: 10))),
    _c(
        membresia: 11,
        nombre: 'MensualVencido',
        tipoDuracion: 'mensual',
        fechaFin: _hoy().subtract(const Duration(days: 1))),
    _c(
        membresia: 12,
        nombre: 'SemanalVigente',
        tipoDuracion: 'semanal_fija',
        fechaFin: _hoy()),
    _c(membresia: 13, nombre: 'SemanalSinPlan', tipoDuracion: 'semanal_fija'),
  ];

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clientesEstatusProvider.overrideWith((_) async => clientes),
          vencimientosProvider.overrideWith((_) async => []),
          ingresosSemanaProvider.overrideWith((_) async => 0.0),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Abre el embudo y elige una opción por su llave.
  Future<void> filtrar(WidgetTester tester, String id) async {
    await tester.tap(find.byKey(const ValueKey('filtros-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(id)));
    await tester.pumpAndSettle();
  }

  testWidgets('el embudo abre los dos grupos de filtros', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('filtros-menu')));
    await tester.pumpAndSettle();

    expect(find.text('PLAN'), findsOneWidget);
    expect(find.text('ESTATUS'), findsOneWidget);
    expect(find.text('Mensuales'), findsOneWidget);
    expect(find.text('Semanales'), findsOneWidget);
    expect(find.text('Vigentes'), findsOneWidget);
    expect(find.text('Inactivos'), findsOneWidget);
    // Un "Todos" por grupo.
    expect(find.text('Todos'), findsNWidgets(2));
  });

  testWidgets('sin filtros lista los 4 y el KPI Activos cuenta solo vigentes',
      (tester) async {
    await pump(tester);

    expect(find.text('DIRECTORIO · 4 MIEMBROS'), findsOneWidget);
    // 2 de los 4 están vigentes (el vencido ayer y el sin plan no cuentan).
    expect(find.text('2'), findsWidgets);
    expect(find.text('MensualVigente Test'), findsOneWidget);
    expect(find.text('SemanalSinPlan Test'), findsOneWidget);
  });

  testWidgets('el filtro Inactivos deja el vencido ayer y el sin plan',
      (tester) async {
    await pump(tester);
    await filtrar(tester, 'est-inactivos');

    expect(find.text('DIRECTORIO · 2 MIEMBROS'), findsOneWidget);
    expect(find.text('MensualVencido Test'), findsOneWidget);
    expect(find.text('SemanalSinPlan Test'), findsOneWidget);
    expect(find.text('MensualVigente Test'), findsNothing);
  });

  testWidgets('el filtro Vigentes incluye al que vence hoy', (tester) async {
    await pump(tester);
    await filtrar(tester, 'est-vigentes');

    expect(find.text('DIRECTORIO · 2 MIEMBROS'), findsOneWidget);
    expect(find.text('SemanalVigente Test'), findsOneWidget);
    expect(find.text('MensualVencido Test'), findsNothing);
  });

  testWidgets('plan y estatus se combinan', (tester) async {
    await pump(tester);
    await filtrar(tester, 'plan-mensual');
    expect(find.text('DIRECTORIO · 2 MIEMBROS'), findsOneWidget);

    await filtrar(tester, 'est-inactivos');

    expect(find.text('DIRECTORIO · 1 MIEMBROS'), findsOneWidget);
    expect(find.text('MensualVencido Test'), findsOneWidget);
    expect(find.text('SemanalSinPlan Test'), findsNothing);
  });

  testWidgets('un filtro sin resultados avisa que es por el filtro',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Solo un mensual vigente: filtrar por Inactivos no deja a nadie.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clientesEstatusProvider.overrideWith((_) async => [clientes.first]),
          vencimientosProvider.overrideWith((_) async => []),
          ingresosSemanaProvider.overrideWith((_) async => 0.0),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await filtrar(tester, 'est-inactivos');

    expect(find.text('Ningún miembro coincide con el filtro'), findsOneWidget);
    expect(find.text('No hay miembros registrados'), findsNothing);
  });
}
