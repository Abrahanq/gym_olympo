import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/plan.dart';
import '../../providers/planes_provider.dart';
import '../../providers/pagos_provider.dart';

class RenovarDialog extends ConsumerStatefulWidget {
  final String clienteId;
  final String? suscripcionActualId;

  const RenovarDialog({
    super.key,
    required this.clienteId,
    this.suscripcionActualId,
  });

  @override
  ConsumerState<RenovarDialog> createState() => _RenovarDialogState();
}

class _RenovarDialogState extends ConsumerState<RenovarDialog> {
  final _formKey = GlobalKey<FormState>();
  Plan? _planSel;
  final _montoCtrl = TextEditingController();
  String _moneda = 'USD';
  final _pagoCtrl = TextEditingController();
  final _tasaCtrl = TextEditingController();
  String _metodo = 'efectivo';
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _montoCtrl.dispose();
    _pagoCtrl.dispose();
    _tasaCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_planSel == null) {
      setState(() => _error = 'Selecciona un plan');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final suscRepo = ref.read(suscripcionesRepositoryProvider);
      final susc = await suscRepo.renovar(
        clienteId: widget.clienteId,
        planId: _planSel!.id,
        montoTotalUsd: double.parse(_montoCtrl.text.trim()),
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
        clienteId: widget.clienteId,
        suscripcionId: susc.id,
        moneda: _moneda,
        monto: pagoMonto,
        tasaCambio: tasa,
        montoUsd: montoUsd,
        metodo: _metodo,
      );

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final planesAsync = ref.watch(planesProvider);

    return AlertDialog(
      title: const Text('Renovar suscripción'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              planesAsync.when(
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
                error: (e, _) => Text('Error: $e'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _montoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monto total (USD)'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Requerido' : null,
              ),
              const SizedBox(height: 12),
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
              TextFormField(
                controller: _pagoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Pago inicial'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Requerido';
                  final n = double.tryParse(v.trim());
                  if (n == null || n <= 0) return 'Debe ser mayor que cero';
                  return null;
                },
              ),
              if (_moneda == 'VES') ...[
                const SizedBox(height: 8),
                TextFormField(
                  controller: _tasaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Tasa de cambio (Bs/USD)'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                ),
              ],
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _metodo,
                items: const [
                  DropdownMenuItem(value: 'efectivo', child: Text('Efectivo')),
                  DropdownMenuItem(value: 'transferencia', child: Text('Transferencia')),
                  DropdownMenuItem(value: 'pago_movil', child: Text('Pago móvil')),
                  DropdownMenuItem(value: 'otro', child: Text('Otro')),
                ],
                onChanged: (v) => setState(() => _metodo = v!),
                decoration: const InputDecoration(labelText: 'Método'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _loading ? null : _guardar,
          child: _loading
              ? const SizedBox(
                  height: 18, width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Renovar'),
        ),
      ],
    );
  }
}
