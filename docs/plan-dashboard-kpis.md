# Plan: KPIs más pequeños + colapsables al hacer scroll

**Archivo afectado:** `lib/features/dashboard/dashboard_screen.dart` (único archivo a tocar).

## Objetivo

1. Las 4 tarjetas de resumen (Activos / Por vencer / Por cobrar / Ingresos semana) se muestran **más compactas**.
2. Al bajar para ver el directorio de miembros, las tarjetas **desaparecen** (scrollean fuera de vista). El **buscador queda fijo** arriba, siempre visible.

## Estado actual

El `body` (método `build`, líneas ~95-176) es un `Column` con: banner de vencimientos, buscador y grid de KPIs fijos arriba, y un `Expanded(ListView.builder)` con la lista de miembros. Los KPIs y el buscador nunca scrollean; solo la lista.

## Cambio 1 — Reestructurar el `body`

Dejar fijos solo el **banner de vencimientos** y el **buscador**. Meter KPIs + encabezado "DIRECTORIO" + lista de miembros dentro de un único `CustomScrollView`, para que los KPIs scrolleen fuera de vista mientras el buscador permanece fijo.

Estructura nueva:

```dart
body: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    // FIJO: banner de vencimientos  (mismo widget _VencimientosBanner, sin cambios)
    // FIJO: buscador                 (mismo Padding + TextField, sin cambios)
    Expanded(
      child: CustomScrollView(
        slivers: [
          // KPIs → se van al scrollear
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _KpiGrid(
                activos: activos,
                porVencer: porVencer,
                porCobrarMonto: porCobrarMonto,
                ingresosSemana: ingresosW,
                isDark: isDark,
                isMobile: isMobile,
              ),
            ),
          ),
          // Encabezado DIRECTORIO · N MIEMBROS
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
              child: clientes.whenData((list) {
                final total = allClientes.where((c) => c.activo).length;
                return Text(
                  'DIRECTORIO · $total MIEMBROS',
                  style: GoogleFonts.hankenGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .08,
                      color: isDark
                          ? OlympoColors.darkTextMute
                          : OlympoColors.lightTextMute),
                );
              }).valueOrNull ??
                  const SizedBox.shrink(),
            ),
          ),
          // Lista de miembros
          clientes.when(
            data: (list) => list.isEmpty
                ? SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyState(hasQuery: query.isNotEmpty),
                  )
                : SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    sliver: SliverList.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) =>
                          _MemberRow(c: list[i], isMobile: isMobile),
                    ),
                  ),
            loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator())),
            error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('Error: $e'))),
          ),
        ],
      ),
    ),
  ],
)
```

Notas:
- `_KpiGrid` ya usa `shrinkWrap: true` + `NeverScrollableScrollPhysics`, así que funciona dentro de un `SliverToBoxAdapter` sin cambios.
- Mantener los mismos paddings/márgenes actuales del buscador y el encabezado.
- Los estados `loading` / `error` / vacío deben usar `SliverFillRemaining` (NO `Expanded`/`Center` sueltos), porque ahora están dentro de un `CustomScrollView`.

## Cambio 2 — Hacer los KPIs más compactos

En `_KpiGrid` (líneas ~302-313):
- `childAspectRatio`: móvil `1.4 → 1.9`, escritorio `1.6 → 2.2`.
- `mainAxisSpacing`: `10 → 8`.
- `crossAxisSpacing`: `10 → 8`.

En `_KpiCard` (líneas ~348-388):
- Padding interno: `EdgeInsets.all(16) → EdgeInsets.all(12)`.
- `SizedBox(height: 10) → 6` entre el label y el valor.
- Icono: `size: 16 → 14`.
- Valor grande (`GoogleFonts.archivo`): `fontSize: 28 → 22`.
- Valor mono (`GoogleFonts.jetBrainsMono`): `fontSize: 18 → 15`.

## Verificación

1. `flutter analyze` sin errores.
2. Correr en Chrome y comprobar en móvil (<768px) y escritorio:
   - (a) Las tarjetas se ven más chicas.
   - (b) Al scrollear hacia abajo, los KPIs desaparecen y el buscador se mantiene fijo.
   - (c) Al subir, los KPIs vuelven a aparecer.
   - (d) Estados vacío / cargando / error siguen ocupando bien la pantalla.

## Riesgos

- Solo es layout: no toca providers, datos ni Supabase.
- Punto delicado: los estados `loading/error/empty` dentro del `CustomScrollView` deben ir con `SliverFillRemaining`.
