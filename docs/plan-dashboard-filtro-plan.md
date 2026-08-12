# Plan: Filtro de directorio por tipo de plan (Mensual / Semanal)

**Archivos afectados:**
- `lib/providers/clientes_provider.dart` (agregar estado del filtro)
- `lib/features/dashboard/dashboard_screen.dart` (icono + lógica de filtrado)

> Nota: este cambio es independiente del plan `plan-dashboard-kpis.md`, pero se
> compone bien con él. Si el refactor de KPIs (CustomScrollView) ya se aplicó,
> guiarse por los **nombres de widgets** y no por números de línea, porque la
> estructura del `body` habrá cambiado.

## Objetivo

Agregar un filtro en la pantalla principal para el **directorio de miembros**,
que permita ver:
- **Todos** (por defecto)
- Solo **Mensuales** (`tipo_duracion == 'mensual'`)
- Solo **Semanales** (`tipo_duracion == 'semanal_fija'`)

Se activa desde un **icono en la parte superior derecha** (AppBar actions).
El filtro NO afecta las tarjetas KPI (esas siguen mostrando totales globales);
solo afecta la lista del directorio y el conteo del encabezado "DIRECTORIO · N MIEMBROS".

## Cambio 1 — Estado del filtro (`clientes_provider.dart`)

Agregar al final del archivo:

```dart
enum PlanFilter { todos, mensual, semanal }

final planFilterProvider = StateProvider<PlanFilter>((_) => PlanFilter.todos);
```

## Cambio 2 — Icono de filtro en el AppBar (`dashboard_screen.dart`)

En el `AppBar.actions` (método `build`), agregar un botón de filtro **visible en
móvil y escritorio** (hoy `actions` solo renderiza iconos en móvil dentro de
`if (isMobile)`; el filtro va FUERA de ese bloque, para que aparezca siempre).

Colocarlo como primer item de `actions`, antes del bloque `if (isMobile) ...`:

```dart
actions: [
  _FilterMenuButton(isDark: isDark),      // ← nuevo, siempre visible
  if (isMobile) ...[
    // ... theme toggle + logout existentes, sin cambios ...
  ],
],
```

Crear el widget `_FilterMenuButton` (un `PopupMenuButton<PlanFilter>` que
funciona igual en móvil y escritorio). Muestra un punto de acento sobre el icono
cuando hay un filtro activo (distinto de "Todos"):

```dart
class _FilterMenuButton extends ConsumerWidget {
  final bool isDark;
  const _FilterMenuButton({required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(planFilterProvider);
    final active = current != PlanFilter.todos;
    final dimColor =
        isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;

    return PopupMenuButton<PlanFilter>(
      tooltip: 'Filtrar directorio',
      initialValue: current,
      onSelected: (v) =>
          ref.read(planFilterProvider.notifier).state = v,
      itemBuilder: (_) => const [
        PopupMenuItem(value: PlanFilter.todos, child: Text('Todos')),
        PopupMenuItem(value: PlanFilter.mensual, child: Text('Mensuales')),
        PopupMenuItem(value: PlanFilter.semanal, child: Text('Semanales')),
      ],
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.filter_list,
              size: 20,
              color: active ? OlympoColors.accent : dimColor),
          if (active)
            Positioned(
              right: -1,
              top: -1,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: OlympoColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
```

- El archivo ya importa `flutter_riverpod` (`ConsumerWidget` disponible),
  `theme.dart` (`OlympoColors`) y el provider vive en `clientes_provider.dart`
  (ya importado como `clientes_provider.dart`). Verificar que `planFilterProvider`
  quede accesible (mismo import).

## Cambio 3 — Aplicar el filtro a la lista y al conteo (`dashboard_screen.dart`)

En el método `build`, tras obtener la lista de clientes, derivar la lista visible
según el filtro. Watch del provider:

```dart
final planFilter = ref.watch(planFilterProvider);

List<ClienteEstatus> _applyFilter(List<ClienteEstatus> list) => switch (planFilter) {
      PlanFilter.todos => list,
      PlanFilter.mensual =>
          list.where((c) => c.tipoDuracion == 'mensual').toList(),
      PlanFilter.semanal =>
          list.where((c) => c.tipoDuracion == 'semanal_fija').toList(),
    };
```

(Definir la función/closure dentro de `build`, o inline la lógica donde se
construye la lista — lo que quede más limpio.)

Puntos donde aplicar:

1. **Lista del directorio** — donde hoy se hace `clientes.when(data: (list) => ...)`
   para construir el `ListView`/`SliverList`, usar `_applyFilter(list)` en lugar
   de `list` para el `itemCount` e `itemBuilder`. Si la lista filtrada queda
   vacía, mostrar el estado vacío (`_EmptyState`) — considerar `hasQuery` para
   el mensaje, pero si el vacío se debe al filtro y no a la búsqueda, igual el
   `_EmptyState` genérico sirve.

2. **Encabezado "DIRECTORIO · N MIEMBROS"** — el conteo debe reflejar la lista
   filtrada. Reemplazar el cálculo actual del total por el largo de la lista
   filtrada de activos, p. ej.:
   ```dart
   final total = _applyFilter(allClientes).where((c) => c.activo).length;
   ```

> NO tocar las tarjetas KPI (`_KpiGrid`): `activos`, `porVencer`,
> `porCobrarMonto` e `ingresosW` siguen calculándose sobre la lista completa.

## Verificación

1. `flutter analyze` sin errores.
2. Correr en Chrome (móvil <768px y escritorio):
   - (a) Aparece el icono de filtro arriba a la derecha en ambos tamaños.
   - (b) Al elegir "Mensuales" la lista muestra solo miembros con plan mensual;
     "Semanales" solo los semanales; "Todos" los muestra a todos.
   - (c) El icono muestra el punto de acento cuando el filtro no es "Todos".
   - (d) El conteo del encabezado cambia según el filtro.
   - (e) Las tarjetas KPI NO cambian al filtrar.
   - (f) El filtro se combina bien con la búsqueda (filtra sobre los resultados
     buscados).

## Riesgos

- Solo lógica de UI/estado: no toca Supabase, la vista `v_cliente_estatus` ya
  expone `tipo_duracion`.
- Miembros sin suscripción (`tipoDuracion == null`) no aparecen al elegir
  Mensuales/Semanales; sí aparecen en "Todos". Es el comportamiento esperado.
