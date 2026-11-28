import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_olympo/data/pagos_repository.dart';
import 'package:gym_olympo/features/clientes/cliente_detalle_screen.dart';
import 'package:gym_olympo/models/cliente_estatus.dart';
import 'package:gym_olympo/models/pago.dart';
import 'package:gym_olympo/models/registro_recepcion.dart';
import 'package:gym_olympo/providers/clientes_provider.dart';
import 'package:gym_olympo/providers/pagos_provider.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('enriquecerPagos', () {
    test('asigna operador desde registro_recepcion, alta, perfil u obs y marca anulados',
        () {
      const pCobroId = '11111111-1111-1111-1111-111111111111';
      const pAltaId = '22222222-2222-2222-2222-222222222222';
      const pAppId = '33333333-3333-3333-3333-333333333333';
      const pAnulacionId = '44444444-4444-4444-4444-444444444444';
      const suscAltaId = 'aaaa1111-1111-1111-1111-111111111111';

      final pagos = [
        Pago(
          id: pAnulacionId,
          suscripcionId: 's1',
          clienteId: 'c1',
          fechaPago: DateTime(2026, 11, 28),
          moneda: 'USD',
          monto: -20,
          montoUsd: -20,
          metodo: 'efectivo',
          observaciones:
              'Anula el pago $pCobroId — cargado dos veces — por Edixon Carrero',
          createdAt: DateTime(2026, 11, 28, 11, 0),
        ),
        Pago(
          id: pCobroId,
          suscripcionId: 's1',
          clienteId: 'c1',
          fechaPago: DateTime(2026, 11, 28),
          moneda: 'USD',
          monto: 20,
          montoUsd: 20,
          metodo: 'efectivo',
          createdAt: DateTime(2026, 11, 28, 10, 0),
        ),
        Pago(
          id: pAltaId,
          suscripcionId: suscAltaId,
          clienteId: 'c1',
          fechaPago: DateTime(2026, 11, 1),
          moneda: 'USD',
          monto: 25,
          montoUsd: 25,
          metodo: 'transferencia',
          createdAt: DateTime(2026, 11, 1, 8, 30),
        ),
        Pago(
          id: pAppId,
          suscripcionId: 's2',
          clienteId: 'c1',
          fechaPago: DateTime(2026, 10, 15),
          moneda: 'USD',
          monto: 15,
          montoUsd: 15,
          metodo: 'pago_movil',
          registradoPor: 'perfil-admin-1',
          observaciones: 'Abono inicial desde la app',
          createdAt: DateTime(2026, 10, 15, 9, 0),
        ),
      ];

      final registros = [
        RegistroRecepcion(
          id: 'r1',
          createdAt: DateTime(2026, 11, 28, 10, 0),
          operadorNombre: 'Robert Contreras',
          accion: 'cobrar',
          clienteId: 'c1',
          pagoId: pCobroId,
          detalle: '\$20.00 · efectivo',
        ),
        RegistroRecepcion(
          id: 'r2',
          createdAt: DateTime(2026, 11, 1, 8, 30),
          operadorNombre: 'Jose Angel Aranguren',
          accion: 'alta',
          clienteId: 'c1',
          suscripcionId: suscAltaId,
          detalle: 'Mensual · \$25.00',
        ),
      ];

      final res = enriquecerPagos(
        pagos: pagos,
        registros: registros,
        perfilesPorId: {'perfil-admin-1': 'Abrahan Quintero'},
      );

      expect(res[0].operador, 'Edixon Carrero');
      expect(res[0].esCorreccion, isTrue);
      expect(res[0].anulado, isFalse);

      expect(res[1].operador, 'Robert Contreras');
      expect(res[1].anulado, isTrue);

      expect(res[2].operador, 'Jose Angel Aranguren');
      expect(res[2].anulado, isFalse);

      expect(res[3].operador, 'Abrahan Quintero');
      expect(res[3].observaciones, 'Abono inicial desde la app');
    });
  });

  group('ClienteDetalleScreen', () {
    testWidgets(
        'muestra operador y concepto en historial de pagos y actividad de recepción',
        (tester) async {
      const clienteId = 'c-test-1';
      const pagoId = '11111111-1111-1111-1111-111111111111';

      final estatus = ClienteEstatus(
        clienteId: clienteId,
        numeroMembresia: 42,
        nombre: 'María',
        apellido: 'Pérez',
        cedula: '20123456',
        telefono: '04141234567',
        activo: true,
        suscripcionId: 's-1',
        plan: 'Mensual',
        tipoDuracion: 'mensual',
        fechaInicio: DateTime(2026, 11, 1),
        fechaFin: DateTime(2026, 12, 1),
        montoTotalUsd: 25,
        pagadoUsd: 25,
        saldoUsd: 0,
        estatus: 'Mensual completo',
      );

      final pagos = [
        Pago(
          id: '22222222-2222-2222-2222-222222222222',
          suscripcionId: 's-1',
          clienteId: clienteId,
          fechaPago: DateTime(2026, 11, 28),
          moneda: 'USD',
          monto: -25,
          montoUsd: -25,
          metodo: 'efectivo',
          observaciones:
              'Anula el pago $pagoId — cargado dos veces — por Edixon Carrero',
          operador: 'Edixon Carrero',
          createdAt: DateTime(2026, 11, 28, 11, 0),
        ),
        Pago(
          id: pagoId,
          suscripcionId: 's-1',
          clienteId: clienteId,
          fechaPago: DateTime(2026, 11, 28),
          moneda: 'USD',
          monto: 25,
          montoUsd: 25,
          metodo: 'efectivo',
          observaciones: 'Pago mensual completo',
          operador: 'Robert Contreras',
          anulado: true,
          createdAt: DateTime(2026, 11, 28, 10, 0),
        ),
      ];

      final movs = [
        RegistroRecepcion(
          id: 'm1',
          createdAt: DateTime(2026, 11, 28, 11, 0),
          operadorNombre: 'Edixon Carrero',
          accion: 'anular_pago',
          clienteId: clienteId,
          detalle: 'Anuló \$25.00 — cargado dos veces',
        ),
        RegistroRecepcion(
          id: 'm2',
          createdAt: DateTime(2026, 11, 28, 9, 30),
          operadorNombre: 'Jose Angel Aranguren',
          accion: 'actualizar',
          clienteId: clienteId,
          detalle: 'Actualizó teléfono, bloque',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clienteEstatusProvider(clienteId).overrideWith((_) async => estatus),
            pagosClienteProvider(clienteId).overrideWith((_) async => pagos),
            movimientosClienteProvider(clienteId)
                .overrideWith((_) async => movs),
          ],
          child: const MaterialApp(
            home: ClienteDetalleScreen(clienteId: clienteId),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('HISTORIAL DE PAGOS'), findsOneWidget);
      expect(find.text('Por Robert Contreras'), findsOneWidget);
      expect(find.text('Pago mensual completo'), findsOneWidget);
      expect(find.text('ANULADO'), findsOneWidget);

      expect(find.text('Anulado por Edixon Carrero'), findsOneWidget);
      expect(find.text('CORRECCIÓN'), findsOneWidget);
      expect(find.text('Anulación · cargado dos veces'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('ACTIVIDAD Y MODIFICACIONES'),
        300,
      );
      expect(find.text('ACTIVIDAD Y MODIFICACIONES'), findsOneWidget);
      expect(find.text('Anuló pago'), findsOneWidget);
      expect(find.text('Actualizó datos'), findsOneWidget);
      expect(find.text('Jose Angel Aranguren'), findsOneWidget);
      expect(find.text('Actualizó teléfono, bloque'), findsOneWidget);
    });
  });
}
