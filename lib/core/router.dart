import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/forbidden_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/clientes/cliente_form_screen.dart';
import '../features/clientes/cliente_detalle_screen.dart';
import '../features/caja/cierre_caja_screen.dart';
import '../features/vencimientos/vencimientos_screen.dart';
import '../features/por_cobrar/por_cobrar_screen.dart';
import '../features/aforo/aforo_screen.dart';
import '../features/asistencia/asistencia_screen.dart';
import 'shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);
  final rolAsync = ref.watch(rolProvider);

  return GoRouter(
    initialLocation: '/dashboard',
    redirect: (context, state) {
      final isLoggedIn = authState.valueOrNull?.session != null;
      final path = state.matchedLocation;

      if (!isLoggedIn && path != '/login') return '/login';
      if (isLoggedIn && path == '/login') return '/dashboard';

      // Only redirect once the role is known (avoids flicker during load)
      if (isLoggedIn && path != '/forbidden') {
        final rol = rolAsync.valueOrNull;
        if (rol != null && rol != 'admin' && rol != 'super_admin') {
          return '/forbidden';
        }
      }

      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/forbidden', builder: (_, _) => const ForbiddenScreen()),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
              path: '/dashboard', builder: (_, _) => const DashboardScreen()),
          GoRoute(
              path: '/clientes/nuevo',
              builder: (_, _) => const ClienteFormScreen()),
          GoRoute(
            path: '/clientes/:id',
            builder: (_, state) =>
                ClienteDetalleScreen(clienteId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/clientes/:id/editar',
            builder: (_, state) =>
                ClienteFormScreen(clienteId: state.pathParameters['id']),
          ),
          GoRoute(
              path: '/caja', builder: (_, _) => const CierreCajaScreen()),
          GoRoute(
              path: '/vencimientos',
              builder: (_, _) => const VencimientosScreen()),
          GoRoute(
              path: '/por-cobrar',
              builder: (_, _) => const PorCobrarScreen()),
          GoRoute(
              path: '/aforo', builder: (_, _) => const AforoScreen()),
          GoRoute(
              path: '/asistencia',
              builder: (_, _) => const AsistenciaScreen()),
        ],
      ),
    ],
    errorBuilder: (_, state) => Scaffold(
      body: Center(child: Text('Ruta no encontrada: ${state.error}')),
    ),
  );
});
