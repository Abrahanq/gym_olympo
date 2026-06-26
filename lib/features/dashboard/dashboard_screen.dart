import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../models/cliente_estatus.dart';
import '../../providers/auth_provider.dart';
import '../../providers/clientes_provider.dart';
import '../../providers/caja_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientes = ref.watch(clientesEstatusProvider);
    final vencimientos = ref.watch(vencimientosProvider);
    final query = ref.watch(searchQueryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('GYM OLYMPO'),
        actions: [
          IconButton(
            icon: const Icon(Icons.point_of_sale),
            tooltip: 'Cierre de caja',
            onPressed: () => context.go('/caja'),
          ),
          IconButton(
            icon: const Icon(Icons.schedule),
            tooltip: 'Aforo',
            onPressed: () => context.go('/aforo'),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Salir',
            onPressed: () async {
              await ref.read(authRepositoryProvider).signOut();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Banner vencimientos
          vencimientos.when(
            data: (list) => list.isEmpty
                ? const SizedBox.shrink()
                : GestureDetector(
                    onTap: () => context.go('/vencimientos'),
                    child: Container(
                      width: double.infinity,
                      color: Colors.amber.shade700,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Colors.white),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${list.length} suscripción(es) por vencer en los próximos días — toca para ver',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          // Buscador
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar por cédula o N° membresía…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () =>
                            ref.read(searchQueryProvider.notifier).state = '',
                      )
                    : null,
              ),
              onChanged: (v) =>
                  ref.read(searchQueryProvider.notifier).state = v,
            ),
          ),
          // Lista
          Expanded(
            child: clientes.when(
              data: (list) => list.isEmpty
                  ? const Center(child: Text('Sin resultados'))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _ClienteTile(list[i]),
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/clientes/nuevo'),
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo cliente'),
      ),
    );
  }
}

class _ClienteTile extends StatelessWidget {
  final ClienteEstatus c;
  const _ClienteTile(this.c);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        onTap: () => context.go('/clientes/${c.clienteId}'),
        leading: CircleAvatar(
          backgroundColor: estatusBg(c.estatus),
          child: Text(
            c.numeroMembresia.toString(),
            style: TextStyle(
                color: estatusColor(c.estatus),
                fontWeight: FontWeight.bold,
                fontSize: 12),
          ),
        ),
        title: Text(c.nombreCompleto,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('CI: ${c.cedula}  ·  ${c.plan ?? 'Sin plan'}'),
        trailing: _EstatusBadge(c.estatus),
      ),
    );
  }
}

class _EstatusBadge extends StatelessWidget {
  final String estatus;
  const _EstatusBadge(this.estatus);

  @override
  Widget build(BuildContext context) {
    final label = switch (estatus) {
      'Mensual completo' => 'Mensual',
      'Semanal completo' => 'Semanal',
      'Abonado (con deuda)' => 'Abonado',
      'Pendiente por pagar' => 'Pendiente',
      _ => estatus,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: estatusBg(estatus),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: estatusColor(estatus)),
      ),
      child: Text(label,
          style: TextStyle(
              color: estatusColor(estatus),
              fontSize: 12,
              fontWeight: FontWeight.w600)),
    );
  }
}
