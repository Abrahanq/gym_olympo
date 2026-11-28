/// Estado de pago de un socio **en el momento en que entró**.
///
/// No sale de `v_cliente_estatus`, que dice cómo está hoy: sale de lo que
/// decidió la puerta al dejarlo pasar. Así el reporte de un día pasado no
/// cambia porque el socio haya pagado después.
enum EstadoPago {
  solvente('Solvente'),
  exento('Exento'),
  /// Recepción le abrió estando al día (p. ej. por el anti-passback).
  autorizado('Autorizado en recepción'),
  /// Recepción le abrió debiendo, o sin período vigente.
  noSolvente('No solvente'),
  /// Un motivo que este código no conoce. Se muestra el texto tal cual.
  otro('Otro');

  final String label;
  const EstadoPago(this.label);
}

/// Clasifica un acceso permitido a partir de `metodo` y `razon_rechazo`.
///
/// Los textos los escribe la base del kiosco (repositorio `olympo_puerta`):
/// - `validar_acceso`, en `base/20-acceso-qr.sql`: «Acceso permitido» y
///   «Acceso permitido — exento de pago».
/// - `renovar_pendiente`, en `base/25-recepcion.sql`:
///   «Autorizado por X — queda debiendo».
/// - `registrar_paso_manual`, en `base/26-gestion.sql`:
///   «Dejado pasar por X — motivo · se le registró el período».
///
/// «Dejado pasar» no implica deuda: también es la salida para el
/// anti-passback de alguien al día. Solo es «no solvente» si el texto dice que
/// queda debiendo o que hubo que abrirle un período.
EstadoPago clasificarEstadoPago(String? metodo, String? motivo) {
  final m = (motivo ?? '').trim();
  if (m == 'Acceso permitido') return EstadoPago.solvente;
  if (m.startsWith('Acceso permitido') && m.contains('exento')) {
    return EstadoPago.exento;
  }
  if (metodo == 'recepcion') {
    if (m.contains('debiendo') || m.contains('se le registró el período')) {
      return EstadoPago.noSolvente;
    }
    return EstadoPago.autorizado;
  }
  return EstadoPago.otro;
}

/// Venezuela está en UTC−4 todo el año (sin horario de verano). Se fija aquí en
/// vez de usar la zona del dispositivo para que el reporte salga igual desde un
/// navegador con otra zona horaria.
const kOffsetVenezuela = Duration(hours: -4);

/// Pasa un instante a la hora de pared de Venezuela, como `DateTime` local sin
/// zona (los componentes son los que se leen en el reloj del gimnasio).
DateTime aHoraVenezuela(DateTime instante) {
  final v = instante.toUtc().add(kOffsetVenezuela);
  return DateTime(v.year, v.month, v.day, v.hour, v.minute, v.second);
}

class Asistencia {
  /// Hora de entrada, en hora de Venezuela.
  final DateTime hora;
  final String? clienteId;
  final int? numeroMembresia;
  final String nombre;
  final String? cedula;
  /// Plan de la última suscripción que había empezado ese día.
  final String? plan;
  final String metodo;
  final String motivo;
  final EstadoPago estado;

  const Asistencia({
    required this.hora,
    required this.clienteId,
    required this.numeroMembresia,
    required this.nombre,
    required this.cedula,
    required this.plan,
    required this.metodo,
    required this.motivo,
    required this.estado,
  });

  /// Texto de la columna «Pago»: la etiqueta, y para recepción también quién
  /// autorizó, que es lo que alguien va a querer saber a fin de mes.
  String get estadoTexto => switch (estado) {
        EstadoPago.autorizado || EstadoPago.noSolvente =>
          '${estado.label} ($motivo)',
        EstadoPago.otro => motivo,
        _ => estado.label,
      };
}
