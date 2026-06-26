import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/formatters.dart';
import '../../providers/caja_provider.dart';

class VencimientosScreen extends ConsumerWidget {
  const VencimientosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vencAsync = ref.watch(vencimientosProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vencimientos próximos'),
        leading: BackButton(onPressed: () => context.go('/dashboard')),
      ),
      body: vencAsync.when(
        data: (list) => list.isEmpty
            ? const Center(
                child: Text('No hay vencimientos en los próximos días.'))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final v = list[i];
                  final urgente = v.diasRestantes <= 1;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            urgente ? Colors.red.shade50 : Colors.amber.shade50,
                        child: Text(
                          '${v.diasRestantes}d',
                          style: TextStyle(
                            color: urgente
                                ? Colors.red.shade700
                                : Colors.amber.shade800,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      title: Text(v.nombreCompleto,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          'CI: ${v.cedula} · ${v.plan} · Vence: ${formatDateOnly(v.fechaFin.toIso8601String())}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.chat, color: Colors.green),
                        tooltip: 'WhatsApp',
                        onPressed: () => _openWhatsApp(context, v.telefono,
                            v.nombreCompleto, v.plan, v.diasRestantes),
                      ),
                    ),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Future<void> _openWhatsApp(
    BuildContext context,
    String telefono,
    String nombre,
    String plan,
    int dias,
  ) async {
    final msg = 'Hola $nombre, te recordamos que tu membresía ($plan) '
        '${dias == 0 ? 'vence hoy' : 'vence en $dias día(s)'}. '
        '¡Renueva en GYM OLYMPO!';
    final url = Uri.parse(whatsappUrl(telefono, msg));
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir WhatsApp')),
        );
      }
    }
  }
}
