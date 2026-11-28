import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/pagos_provider.dart';

class PagoDialog extends ConsumerStatefulWidget {
  final String clienteId;
  final String? suscripcionId;

  const PagoDialog({
    super.key,
    required this.clienteId,
    this.suscripcionId,
  });

  @override
  ConsumerState<PagoDialog> createState() => _PagoDialogState();
}

class _PagoDialogState extends ConsumerState<PagoDialog> {
  final _formKey = GlobalKey<FormState>();
  String _moneda = 'USD';
  final _montoCtrl = TextEditingController();
  final _tasaCtrl = TextEditingController();
  String _metodo = 'efectivo';
  final _refCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _montoCtrl.dispose();
    _tasaCtrl.dispose();
    _refCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      final monto = double.parse(_montoCtrl.text.trim());
      double montoUsd;
      double? tasa;
      if (_moneda == 'USD') {
        montoUsd = monto;
      } else {
        tasa = double.parse(_tasaCtrl.text.trim());
        montoUsd = monto / tasa;
      }
      await ref.read(pagosRepositoryProvider).registrar(
        clienteId: widget.clienteId,
        suscripcionId: widget.suscripcionId,
        moneda: _moneda,
        monto: monto,
        tasaCambio: tasa,
        montoUsd: montoUsd,
        metodo: _metodo,
        referencia: _refCtrl.text.trim(),
        observaciones: _obsCtrl.text.trim(),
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
    return AlertDialog(
      title: const Text('Registrar pago / abono'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'USD', label: Text('USD')),
                  ButtonSegment(value: 'VES', label: Text('Bs')),
                ],
                selected: {_moneda},
                onSelectionChanged: (s) =>
                    setState(() => _moneda = s.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _montoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monto'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Requerido' : null,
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
              const SizedBox(height: 8),
              TextFormField(
                controller: _refCtrl,
                decoration: const InputDecoration(
                    labelText: 'Referencia (opcional)'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _obsCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'Concepto / observaciones (opcional)'),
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
              : const Text('Registrar'),
        ),
      ],
    );
  }
}
