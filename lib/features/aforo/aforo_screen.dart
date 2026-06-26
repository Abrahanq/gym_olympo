import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/bloques_provider.dart';

class AforoScreen extends ConsumerWidget {
  const AforoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cargaAsync = ref.watch(cargaBloquesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aforo por bloque'),
        leading: BackButton(onPressed: () => context.go('/dashboard')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(cargaBloquesProvider),
          ),
        ],
      ),
      body: cargaAsync.when(
        data: (bloques) => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: bloques.length,
          itemBuilder: (_, i) {
            final b = bloques[i];
            final pct = b.cupoMax == 0 ? 0.0 : b.ocupados / b.cupoMax;
            final color = b.lleno
                ? Colors.red.shade600
                : pct >= 0.75
                    ? Colors.amber.shade700
                    : Colors.green.shade600;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.access_time, color: color),
                        const SizedBox(width: 8),
                        Text(
                          b.label,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          label: Text(b.turno),
                          backgroundColor: Colors.blue.shade50,
                          labelStyle: TextStyle(color: Colors.blue.shade800),
                          padding: EdgeInsets.zero,
                        ),
                        const Spacer(),
                        if (b.lleno)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.red.shade600),
                            ),
                            child: Text('LLENO',
                                style: TextStyle(
                                    color: Colors.red.shade700,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 8,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${b.ocupados} ocupados',
                            style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                        Text('${b.disponibles} disponibles',
                            style: const TextStyle(color: Colors.black54)),
                        Text('Cupo: ${b.cupoMax}',
                            style: const TextStyle(color: Colors.black54)),
                      ],
                    ),
                  ],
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
}
