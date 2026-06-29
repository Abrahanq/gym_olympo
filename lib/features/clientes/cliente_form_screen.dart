import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme.dart';
import '../../models/carga_bloque.dart';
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
  CargaBloque? _bloqueSel;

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
      ref.read(cargaBloquesProvider.future),
    ]);
    if (!mounted) return;
    final cliente = results[0] as Cliente?;
    final bloques = results[1] as List<CargaBloque>;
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
    final bloquesAsync = ref.watch(cargaBloquesProvider);
    final planes = ref.watch(planesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 768;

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
          padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
          children: [
            _sectionTitle('Datos personales', isDark),
            isMobile
                ? Column(children: [
                    _field(_nombreCtrl, 'Nombre', required: true),
                    _field(_apellidoCtrl, 'Apellido', required: true),
                  ])
                : Row(children: [
                    Expanded(child: _field(_nombreCtrl, 'Nombre', required: true)),
                    const SizedBox(width: 12),
                    Expanded(child: _field(_apellidoCtrl, 'Apellido', required: true)),
                  ]),
            _field(_cedulaCtrl, 'Cédula', required: true),
            isMobile
                ? Column(children: [
                    _field(_telefonoCtrl, 'Teléfono', required: true,
                        type: TextInputType.phone),
                    _field(_correoCtrl, 'Correo',
                        required: _esNuevo, type: TextInputType.emailAddress),
                  ])
                : Row(children: [
                    Expanded(
                      child: _field(_telefonoCtrl, 'Teléfono', required: true,
                          type: TextInputType.phone),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(_correoCtrl, 'Correo',
                          required: _esNuevo, type: TextInputType.emailAddress),
                    ),
                  ]),
            _field(_obsCtrl, 'Observaciones (opcional)', maxLines: 2),
            const SizedBox(height: 8),

            _sectionTitle('Horario asignado', isDark),
            bloquesAsync.when(
              data: (list) {
                final manana = list.where((b) => b.turno == 'mañana').toList();
                final tardeNoche =
                    list.where((b) => b.turno == 'tarde_noche').toList();
                final ordered = [...manana, ...tardeNoche];
                return DropdownButtonFormField<CargaBloque?>(
                  initialValue: _bloqueSel,
                  hint: const Text('Sin bloque'),
                  items: [
                    const DropdownMenuItem<CargaBloque?>(
                        value: null, child: Text('Sin bloque')),
                    ...ordered.map((b) => DropdownMenuItem<CargaBloque?>(
                          value: b,
                          enabled: !b.lleno,
                          child: Text(
                            '${b.label} — ${b.turno == 'mañana' ? 'Mañana' : 'Tarde/Noche'} (${b.ocupados}/${b.cupoMax})${b.lleno ? ' ⛔ LLENO' : ''}',
                            style: TextStyle(
                                color: b.lleno
                                    ? Theme.of(context).disabledColor
                                    : null),
                          ),
                        )),
                  ],
                  onChanged: (v) => setState(() => _bloqueSel = v),
                  decoration: const InputDecoration(labelText: 'Bloque horario'),
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error cargando bloques: $e'),
            ),
            const SizedBox(height: 16),

            if (_esNuevo) ...[
              _sectionTitle('Plan y primer pago', isDark),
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
              const SizedBox(height: 12),
              _field(_montoCtrl, 'Monto total del plan (USD)',
                  required: true, type: TextInputType.number),

              const SizedBox(height: 4),
              // Moneda toggle
              Row(
                children: [
                  for (final m in ['USD', 'VES']) ...[
                    _MonedaToggle(
                      label: m == 'VES' ? 'Bs' : m,
                      selected: _moneda == m,
                      onTap: () => setState(() => _moneda = m),
                      isDark: isDark,
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 12),

              isMobile
                  ? Column(children: [
                      _field(_pagoCtrl,
                          'Monto pagado (${_moneda == 'VES' ? 'Bs' : 'USD'})',
                          required: true, type: TextInputType.number,
                          extraValidator: (v) {
                        final n = double.tryParse(v?.trim() ?? '');
                        if (n == null || n <= 0) return 'Debe ser mayor que cero';
                        return null;
                      }),
                      if (_moneda == 'VES')
                        _field(_tasaCtrl, 'Tasa de cambio (Bs/USD)',
                            required: true, type: TextInputType.number),
                    ])
                  : Row(children: [
                      Expanded(
                        child: _field(_pagoCtrl,
                            'Monto pagado (${_moneda == 'VES' ? 'Bs' : 'USD'})',
                            required: true, type: TextInputType.number,
                            extraValidator: (v) {
                          final n = double.tryParse(v?.trim() ?? '');
                          if (n == null || n <= 0) return 'Debe ser mayor que cero';
                          return null;
                        }),
                      ),
                      if (_moneda == 'VES') ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: _field(_tasaCtrl, 'Tasa de cambio (Bs/USD)',
                              required: true, type: TextInputType.number),
                        ),
                      ],
                    ]),

              isMobile
                  ? Column(children: [
                      _metodoPagoDropdown(),
                      _field(_refCtrl, 'Referencia (opcional)'),
                    ])
                  : Row(children: [
                      Expanded(child: _metodoPagoDropdown()),
                      const SizedBox(width: 12),
                      Expanded(child: _field(_refCtrl, 'Referencia (opcional)')),
                    ]),
            ],

            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark
                      ? OlympoColors.darkBadSoft
                      : OlympoColors.lightBadSoft,
                  borderRadius: BorderRadius.circular(OlympoRadius.input),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark
                        ? OlympoColors.darkBadText
                        : OlympoColors.lightBadText,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _guardar,
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(_esNuevo ? 'Registrar cliente' : 'Guardar cambios'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, bool isDark) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text.toUpperCase(),
          style: GoogleFonts.hankenGrotesk(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: .06,
              color: isDark
                  ? OlympoColors.darkTextDim
                  : OlympoColors.lightTextDim),
        ),
      );

  Widget _field(
    TextEditingController ctrl,
    String label, {
    bool required = false,
    TextInputType type = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? extraValidator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: ctrl,
          keyboardType: type,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label),
          validator: (v) {
            if (required && (v == null || v.trim().isEmpty)) {
              return 'Campo requerido';
            }
            return extraValidator?.call(v);
          },
        ),
      );

  Widget _metodoPagoDropdown() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          initialValue: _metodo,
          items: const [
            DropdownMenuItem(value: 'efectivo', child: Text('Efectivo')),
            DropdownMenuItem(
                value: 'transferencia', child: Text('Transferencia')),
            DropdownMenuItem(value: 'pago_movil', child: Text('Pago móvil')),
            DropdownMenuItem(value: 'otro', child: Text('Otro')),
          ],
          onChanged: (v) => setState(() => _metodo = v!),
          decoration: const InputDecoration(labelText: 'Método de pago'),
        ),
      );
}

// ── Moneda toggle button ──────────────────────────────────────────────────────

class _MonedaToggle extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;
  const _MonedaToggle(
      {required this.label,
      required this.selected,
      required this.isDark,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final accentSoft =
        isDark ? OlympoColors.darkAccentSoft : OlympoColors.lightAccentSoft;
    final accentText =
        isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText;
    final border = isDark ? OlympoColors.darkBorder : OlympoColors.lightBorder;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(OlympoRadius.button),
          border: Border.all(
              color: selected ? OlympoColors.accent : border),
        ),
        child: Text(
          label,
          style: GoogleFonts.jetBrainsMono(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: selected ? accentText : dimColor),
        ),
      ),
    );
  }
}
