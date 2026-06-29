import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/bloques_provider.dart';

class BloqueDialog extends ConsumerStatefulWidget {
  const BloqueDialog({super.key});

  @override
  ConsumerState<BloqueDialog> createState() => _BloqueDialogState();
}

class _BloqueDialogState extends ConsumerState<BloqueDialog> {
  final _formKey = GlobalKey<FormState>();
  TimeOfDay? _hora;
  String _turno = 'mañana';
  final _cupoCtrl = TextEditingController(text: '12');
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _cupoCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_hora == null) {
      setState(() => _error = 'Selecciona una hora');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final h = _hora!;
      final horaStr =
          '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';
      await ref.read(bloquesRepositoryProvider).crearBloque(
        hora: horaStr,
        turno: _turno,
        cupoMax: int.parse(_cupoCtrl.text.trim()),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      final msg = e.toString();
      setState(() {
        _error = msg.contains('unique') || msg.contains('duplicate')
            ? 'Esa hora ya existe'
            : 'Error al guardar: $msg';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Nuevo bloque',
          style: GoogleFonts.archivo(fontWeight: FontWeight.w700)),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Hora ──────────────────────────────────────────────────────
            OutlinedButton.icon(
              onPressed: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: _hora ?? TimeOfDay.now(),
                  builder: (ctx, child) => MediaQuery(
                    data: MediaQuery.of(ctx)
                        .copyWith(alwaysUse24HourFormat: true),
                    child: child!,
                  ),
                );
                if (t != null) setState(() => _hora = t);
              },
              icon: const Icon(Icons.schedule, size: 18),
              label: Text(
                _hora == null
                    ? 'Seleccionar hora'
                    : '${_hora!.hour.toString().padLeft(2, '0')}:${_hora!.minute.toString().padLeft(2, '0')}',
                style: GoogleFonts.jetBrainsMono(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 16),
            // ── Turno ─────────────────────────────────────────────────────
            DropdownButtonFormField<String>(
              initialValue: _turno,
              decoration: const InputDecoration(labelText: 'Turno'),
              items: const [
                DropdownMenuItem(value: 'mañana', child: Text('Mañana')),
                DropdownMenuItem(
                    value: 'tarde_noche', child: Text('Tarde / Noche')),
              ],
              onChanged: (v) => setState(() => _turno = v!),
            ),
            const SizedBox(height: 16),
            // ── Cupo ──────────────────────────────────────────────────────
            TextFormField(
              controller: _cupoCtrl,
              decoration: const InputDecoration(labelText: 'Cupo máximo'),
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n <= 0) return 'Ingresa un número mayor a 0';
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 13)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _loading ? null : _guardar,
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Guardar'),
        ),
      ],
    );
  }
}
