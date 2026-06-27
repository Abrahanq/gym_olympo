import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/bloque.dart';
import '../../models/cliente.dart';
import '../../models/plan.dart';
import '../../providers/bloques_provider.dart';
import '../../providers/planes_provider.dart';
import '../../providers/clientes_provider.dart';
import '../../providers/pagos_provider.dart';

class ClienteFormScreen extends ConsumerStatefulWidget {
  final String? clienteId; // null = nuevo
  const ClienteFormScreen({super.key, this.clienteId});

  @override
  ConsumerState<ClienteFormScreen> createState() => _ClienteFormScreenState();
}

class _ClienteFormScreenState extends ConsumerState<ClienteFormScreen> {
  final _formKey = GlobalKey<FormState>();

  // Datos personales
  final _nombreCtrl = TextEditingController();
  final _apellidoCtrl = TextEditingController();
  final _cedulaCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();

  // Plan
  Plan? _planSel;
  final _montoCtrl = TextEditingController();

  // Pago inicial (solo modo nuevo)
  String _moneda = 'USD';
  final _pagoCtrl = TextEditingController();
  final _tasaCtrl = TextEditingController();
  String _metodo = 'efectivo';
  final _refCtrl = TextEditingController();

  // Bloque
  Bloque? _bloqueSel;

  bool _loading = false;
  bool _initialized = false;
  String? _error;
  bool get _esNuevo => widget.clienteId == null;

  @override
  void initState() {
    super.initState();
    if (widget.clienteId != null) _cargarParaEdicion(widget.clienteId!);
  }

  Future<void> _cargarParaEdicion(String id) async {
    final results = await Future.wait([
      ref.read(clienteByIdProvider(id).future),
      ref.read(bloquesProvider.future),
    ]);
    if (!mounted) return;
    final cliente = results[0] as Cliente?;
    final bloques = results[1] as List<Bloque>;
    if (cliente == null) return;
    setState(() {
      _nombreCtrl.text = cliente.nombre;
      _apellidoCtrl.text = cliente.apellido;
      _cedulaCtrl.text = cliente.cedula;
      _telefonoCtrl.text = cliente.telefono;
      _correoCtrl.text = cliente.correo;
      _obsCtrl.text = cliente.observaciones ?? '';
      if (cliente.bloqueId != null) {
        _bloqueSel =
            bloques.where((b) => b.id == cliente.bloqueId).firstOrNull;
      }
      _initialized = true;
    });
  }

  @override
  void dispose() {
    for (final c in [
      _nombreCtrl, _apellidoCtrl, _cedulaCtrl, _telefonoCtrl,
      _correoCtrl, _obsCtrl, _montoCtrl, _pagoCtrl, _tasaCtrl, _refCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_esNuevo && _planSel == null) {
      setState(() => _error = 'Selecciona un plan');
      return;
    }

    setState(() { _loading = true; _error = null; });

    try {
      final repo = ref.read(clientesRepositoryProvider);

      if (_esNuevo) {
        final cliente = await repo.crear(
          nombre: _nombreCtrl.text.trim(),
          apellido: _apellidoCtrl.text.trim(),
          cedula: _cedulaCtrl.text.trim(),
          telefono: _telefonoCtrl.text.trim(),
          correo: _correoCtrl.text.trim(),
          bloqueId: _bloqueSel?.id,
          observaciones: _obsCtrl.text.trim(),
        );

        final monto = double.parse(_montoCtrl.text.trim());
        final suscRepo = ref.read(suscripcionesRepositoryProvider);
        final susc = await suscRepo.renovar(
          clienteId: cliente.id,
          planId: _planSel!.id,
          montoTotalUsd: monto,
        );

        final pagoMonto = double.parse(_pagoCtrl.text.trim());
        double montoUsd;
        double? tasa;
        if (_moneda == 'USD') {
          montoUsd = pagoMonto;
        } else {
          tasa = double.parse(_tasaCtrl.text.trim());
          montoUsd = pagoMonto / tasa;
        }

        await ref.read(pagosRepositoryProvider).registrar(
          clienteId: cliente.id,
          suscripcionId: susc.id,
          moneda: _moneda,
          monto: pagoMonto,
          tasaCambio: tasa,
          montoUsd: montoUsd,
          metodo: _metodo,
          referencia: _refCtrl.text.trim(),
        );

        if (mounted) context.go('/clientes/${cliente.id}');
      } else {
        await repo.actualizar(
          id: widget.clienteId!,
          nombre: _nombreCtrl.text.trim(),
          apellido: _apellidoCtrl.text.trim(),
          cedula: _cedulaCtrl.text.trim(),
          telefono: _telefonoCtrl.text.trim(),
          correo: _correoCtrl.text.trim(),
          bloqueId: _bloqueSel?.id,
          observaciones: _obsCtrl.text.trim(),
        );
        ref.invalidate(clienteByIdProvider(widget.clienteId!));
        if (mounted) context.pop();
      }

      ref.invalidate(clientesEstatusProvider);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bloques = ref.watch(bloquesProvider);
    final planes = ref.watch(planesProvider);

    if (!_esNuevo && !_initialized) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar cliente')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_esNuevo ? 'Nuevo cliente' : 'Editar cliente'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionTitle('Datos personales'),
            _field(_nombreCtrl, 'Nombre', required: true),
            _field(_apellidoCtrl, 'Apellido', required: true),
            _field(_cedulaCtrl, 'Cédula', required: true),
            _field(_telefonoCtrl, 'Teléfono', required: true,
                type: TextInputType.phone),
            _field(_correoCtrl, 'Correo', required: true,
                type: TextInputType.emailAddress),
            _field(_obsCtrl, 'Observaciones (opcional)'),
            const SizedBox(height: 16),

            _sectionTitle('Horario asignado'),
            bloques.when(
              data: (list) => DropdownButtonFormField<Bloque>(
                initialValue: _bloqueSel,
                hint: const Text('Sin bloque'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Sin bloque')),
                  ...list.map((b) => DropdownMenuItem(
                        value: b,
                        child: Text('${b.label} (${b.turno})'),
                      )),
                ],
                onChanged: (v) => setState(() => _bloqueSel = v),
                decoration: const InputDecoration(labelText: 'Bloque horario'),
              ),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error cargando bloques: $e'),
            ),

            if (_esNuevo) ...[
              const SizedBox(height: 16),
              _sectionTitle('Plan y primer pago'),
              planes.when(
                data: (list) => DropdownButtonFormField<Plan>(
                  initialValue: _planSel,
                  hint: const Text('Selecciona un plan'),
                  items: list
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text(p.nombre),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _planSel = v),
                  validator: (v) => v == null ? 'Requerido' : null,
                  decoration: const InputDecoration(labelText: 'Plan'),
                ),
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Error cargando planes: $e'),
              ),
              _field(_montoCtrl, 'Monto total del plan (USD)',
                  required: true, type: TextInputType.number),

              const SizedBox(height: 12),
              Text('Pago inicial',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'USD', label: Text('USD')),
                  ButtonSegment(value: 'VES', label: Text('Bs')),
                ],
                selected: {_moneda},
                onSelectionChanged: (s) =>
                    setState(() => _moneda = s.first),
              ),
              const SizedBox(height: 8),
              _field(
                _pagoCtrl,
                'Monto pagado',
                required: true,
                type: TextInputType.number,
                extraValidator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  if (n == null || n <= 0) return 'Debe ser mayor que cero';
                  return null;
                },
              ),
              if (_moneda == 'VES')
                _field(_tasaCtrl, 'Tasa de cambio (Bs/USD)',
                    required: true, type: TextInputType.number),

              DropdownButtonFormField<String>(
                initialValue: _metodo,
                items: const [
                  DropdownMenuItem(value: 'efectivo', child: Text('Efectivo')),
                  DropdownMenuItem(value: 'transferencia', child: Text('Transferencia')),
                  DropdownMenuItem(value: 'pago_movil', child: Text('Pago móvil')),
                  DropdownMenuItem(value: 'otro', child: Text('Otro')),
                ],
                onChanged: (v) => setState(() => _metodo = v!),
                decoration: const InputDecoration(labelText: 'Método de pago'),
              ),
              _field(_refCtrl, 'Referencia (opcional)'),
            ],

            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _guardar,
              child: _loading
                  ? const SizedBox(
                      height: 20, width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(_esNuevo ? 'Registrar cliente' : 'Guardar cambios'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
      );

  Widget _field(
    TextEditingController ctrl,
    String label, {
    bool required = false,
    TextInputType type = TextInputType.text,
    String? Function(String?)? extraValidator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: ctrl,
          keyboardType: type,
          decoration: InputDecoration(labelText: label),
          validator: (v) {
            if (required && (v == null || v.trim().isEmpty)) {
              return 'Campo requerido';
            }
            return extraValidator?.call(v);
          },
        ),
      );
}
