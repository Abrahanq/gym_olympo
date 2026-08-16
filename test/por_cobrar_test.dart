import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_olympo/data/clientes_repository.dart';
import 'package:gym_olympo/features/por_cobrar/por_cobrar_screen.dart';
import 'package:gym_olympo/models/cliente_estatus.dart';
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
  required double saldo,
  required DateTime? fechaFin,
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
      montoTotalUsd: 30,
      pagadoUsd: 30 - saldo,
      saldoUsd: saldo,
      estatus: saldo <= 0.01
          ? (tipoDuracion == 'mensual' ? 'Mensual completo' : 'Semanal completo')
          : (saldo >= 30 ? 'Pendiente por pagar' : 'Abonado (con deuda)'),
    );

/// Sustituye la capa Supabase: [porCobrarProvider] corre su lógica real encima.
class _FakeRepo extends ClientesRepository {
  final List<ClienteEstatus> data;
  _FakeRepo(this.data);

  @override
  Future<List<ClienteEstatus>> getEstatus() async => data;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final mensualDeuda = _c(
      membresia: 20,
      nombre: 'MensualDeuda',
      tipoDuracion: 'mensual',
      saldo: 30,
      fechaFin: _hoy().add(const Duration(days: 12)));
  final mensualAbonado = _c(
      membresia: 21,
      nombre: 'MensualAbonado',
      tipoDuracion: 'mensual',
      saldo: 5,
      fechaFin: _hoy().add(const Duration(days: 3)));
  final semanalDeuda = _c(
      membresia: 22,
      nombre: 'SemanalDeuda',
      tipoDuracion: 'semanal_fija',
      saldo: 10,
      fechaFin: _hoy());
  final mensualAlDia = _c(
      membresia: 23,
      nombre: 'MensualAlDia',
      tipoDuracion: 'mensual',
      saldo: 0,
      fechaFin: _hoy().add(const Duration(days: 8)));
  final vencidoConDeuda = _c(
      membresia: 24,
      nombre: 'VencidoConDeuda',
      tipoDuracion: 'mensual',
      saldo: 25,
      fechaFin: _hoy().subtract(const Duration(days: 1)));
  final sinPlanConDeuda = _c(
      membresia: 25,
      nombre: 'SinPlanConDeuda',
      tipoDuracion: 'mensual',
      saldo: 15,
      fechaFin: null);

  final todos = [
    mensualAbonado,
    vencidoConDeuda,
    semanalDeuda,
    mensualAlDia,
    mensualDeuda,
    sinPlanConDeuda,
  ];

  ProviderContainer containerCon(List<ClienteEstatus> data) {
    final c = ProviderContainer(overrides: [
      clientesRepositoryProvider.overrideWithValue(_FakeRepo(data)),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  group('porCobrarProvider', () {
    test('solo incluye períodos en curso con saldo', () async {
      final lista = await containerCon(todos).read(porCobrarProvider.future);

      expect(lista.map((c) => c.nombre),
          ['MensualDeuda', 'SemanalDeuda', 'MensualAbonado']);
    });

    test('excluye al inactivo aunque arrastre deuda', () async {
      final lista = await containerCon(todos).read(porCobrarProvider.future);
      final nombres = lista.map((c) => c.nombre);

      expect(nombres, isNot(contains('VencidoConDeuda')));
      expect(nombres, isNot(contains('SinPlanConDeuda')));
    });

    test('excluye al que está al día', () async {
      final lista = await containerCon(todos).read(porCobrarProvider.future);

      expect(lista.map((c) => c.nombre), isNot(contains('MensualAlDia')));
    });

    test('ordena de mayor a menor deuda', () async {
      final lista = await containerCon(todos).read(porCobrarProvider.future);

      expect(lista.map((c) => c.saldoUsd), [30, 10, 5]);
    });

    test('el que vence hoy sigue siendo cobrable', () async {
      final lista =
          await containerCon([semanalDeuda]).read(porCobrarProvider.future);

      expect(lista.single.nombre, 'SemanalDeuda');
    });
  });

  group('PorCobrarScreen', () {
    Future<void> pump(WidgetTester tester, List<ClienteEstatus> data) async {
      tester.view.physicalSize = const Size(1400, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clientesRepositoryProvider.overrideWithValue(_FakeRepo(data)),
          ],
          child: const MaterialApp(home: PorCobrarScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> filtrar(WidgetTester tester, String id) async {
      await tester.tap(find.byKey(ValueKey(id)));
      await tester.pumpAndSettle();
    }

    testWidgets('lista a los deudores con su saldo y el total', (tester) async {
      await pump(tester, todos);

      expect(find.text('3 MIEMBROS POR COBRAR'), findsOneWidget);
      expect(find.text('MensualDeuda Test'), findsOneWidget);
      expect(find.text('SemanalDeuda Test'), findsOneWidget);
      expect(find.text('MensualAbonado Test'), findsOneWidget);
      expect(find.text('VencidoConDeuda Test'), findsNothing);
      expect(find.text('MensualAlDia Test'), findsNothing);
      // 30 + 10 + 5
      expect(find.text('\$45,00'), findsOneWidget);
    });

    testWidgets('el filtro Mensuales deja solo los mensuales y recalcula el total',
        (tester) async {
      await pump(tester, todos);
      await filtrar(tester, 'pc-mensual');

      expect(find.text('2 MIEMBROS POR COBRAR'), findsOneWidget);
      expect(find.text('MensualDeuda Test'), findsOneWidget);
      expect(find.text('MensualAbonado Test'), findsOneWidget);
      expect(find.text('SemanalDeuda Test'), findsNothing);
      // 30 + 5
      expect(find.text('\$35,00'), findsOneWidget);
    });

    testWidgets('el filtro Semanales deja solo los semanales', (tester) async {
      await pump(tester, todos);
      await filtrar(tester, 'pc-semanal');

      expect(find.text('1 MIEMBRO POR COBRAR'), findsOneWidget);
      expect(find.text('SemanalDeuda Test'), findsOneWidget);
      expect(find.text('MensualDeuda Test'), findsNothing);
    });

    testWidgets('volver a Todos restituye la lista completa', (tester) async {
      await pump(tester, todos);
      await filtrar(tester, 'pc-semanal');
      await filtrar(tester, 'pc-todos');

      expect(find.text('3 MIEMBROS POR COBRAR'), findsOneWidget);
    });

    testWidgets('sin deudores avisa que está todo al día', (tester) async {
      await pump(tester, [mensualAlDia, vencidoConDeuda]);

      expect(find.text('Nadie tiene saldo pendiente'), findsOneWidget);
      expect(find.text('0 MIEMBROS POR COBRAR'), findsOneWidget);
    });

    testWidgets('un filtro sin resultados avisa que es por el filtro',
        (tester) async {
      await pump(tester, [semanalDeuda]);
      await filtrar(tester, 'pc-mensual');

      expect(find.text('Ningún miembro coincide con el filtro'), findsOneWidget);
      expect(find.text('Nadie tiene saldo pendiente'), findsNothing);
    });
  });
}
