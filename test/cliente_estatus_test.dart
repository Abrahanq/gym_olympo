import 'package:flutter_test/flutter_test.dart';
import 'package:gym_olympo/models/cliente_estatus.dart';

ClienteEstatus _cliente({String? suscripcionId, DateTime? fechaFin}) =>
    ClienteEstatus(
      clienteId: 'c1',
      numeroMembresia: 10,
      nombre: 'Ana',
      apellido: 'Pérez',
      cedula: 'V-1',
      telefono: '0414',
      activo: true,
      suscripcionId: suscripcionId,
      fechaFin: fechaFin,
      pagadoUsd: 0,
      saldoUsd: 0,
      estatus: 'Mensual completo',
    );

DateTime _hoy() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

void main() {
  group('vigente', () {
    test('vigente el día del vencimiento — ese día ya está pagado', () {
      final c = _cliente(suscripcionId: 's1', fechaFin: _hoy());
      expect(c.vigente, isTrue);
    });

    test('inactivo el día siguiente al vencimiento, sin gracia', () {
      final c = _cliente(
          suscripcionId: 's1',
          fechaFin: _hoy().subtract(const Duration(days: 1)));
      expect(c.vigente, isFalse);
    });

    test('vigente si aún faltan días', () {
      final c = _cliente(
          suscripcionId: 's1', fechaFin: _hoy().add(const Duration(days: 5)));
      expect(c.vigente, isTrue);
    });

    test('sin plan cuenta como inactivo', () {
      expect(_cliente().vigente, isFalse);
    });
  });

  group('diasRestantes', () {
    test('vence hoy → 0 días, sin importar la hora del día', () {
      expect(_cliente(suscripcionId: 's1', fechaFin: _hoy()).diasRestantes, 0);
    });

    test('venció ayer → -1', () {
      final c = _cliente(
          suscripcionId: 's1',
          fechaFin: _hoy().subtract(const Duration(days: 1)));
      expect(c.diasRestantes, -1);
    });
  });
}
