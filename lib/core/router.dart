import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../features/auth/login_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/clientes/cliente_form_screen.dart';
import '../features/clientes/cliente_detalle_screen.dart';
import '../features/caja/cierre_caja_screen.dart';
import '../features/vencimientos/vencimientos_screen.dart';
import '../features/aforo/aforo_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/dashboard',
    redirect: (context, state) {
      final isLoggedIn = authState.valueOrNull?.session != null;
      final isLogging = state.matchedLocation == '/login';

      if (!isLoggedIn && !isLogging) return '/login';
      if (isLoggedIn && isLogging) return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/dashboard', builder: (_, __) => const DashboardScreen()),
      GoRoute(path: '/clientes/nuevo', builder: (_, __) => const ClienteFormScreen()),
      GoRoute(
        path: '/clientes/:id',
        builder: (_, state) => ClienteDetalleScreen(clienteId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/clientes/:id/editar',
        builder: (_, state) => ClienteFormScreen(clienteId: state.pathParameters['id']),
      ),
      GoRoute(path: '/caja', builder: (_, __) => const CierreCajaScreen()),
      GoRoute(path: '/vencimientos', builder: (_, __) => const VencimientosScreen()),
      GoRoute(path: '/aforo', builder: (_, __) => const AforoScreen()),
    ],
    errorBuilder: (_, state) => Scaffold(
      body: Center(child: Text('Ruta no encontrada: ${state.error}')),
    ),
  );
});
