# Plan: Fecha de inicio vs. fecha de pago + estatus "Vencido" (morado / inactivos)

## Contexto y decisiones tomadas

- El vencimiento del plan se calcula **desde la fecha de inicio** (no desde la de pago).
  La fecha de pago queda solo como registro contable.
- Los miembros vencidos aparecen **en el directorio principal con badge morado** y
  además se pueden aislar con la opción **"Inactivos"** del filtro.
- Al vencer, **se libera su cupo** en el bloque horario (aforo).
- Un miembro vencido **no debe figurar como deudor** ("por cobrar"): en vez de deuda,
  se le ofrece renovar con una nueva fecha de inicio.

**Hecho clave:** la base de datos YA tiene las dos fechas:
`suscripciones.fecha_inicio` (default `current_date`) y `pagos.fecha_pago`
(default `current_date`). Hoy ambas se llenan solas con la fecha del día; falta
exponerlas en los formularios y decidirlas manualmente.

> **Dependencia de orden:** este plan asume que el filtro de directorio de
> `plan-dashboard-filtro-plan.md` ya está aplicado (usa/extiende `planFilterProvider`
> y el enum `PlanFilter`). Ejecutar este plan **después** de aquel.

**Archivos afectados:**
- `supabase/schema.sql` (vistas + trigger de aforo) — y correr el SQL en Supabase.
- `lib/core/theme.dart` (colores morados + `OlympoStatus`)
- `lib/data/pagos_repository.dart` (parámetro `fechaPago`)
- `lib/features/clientes/cliente_form_screen.dart` (2 date pickers)
- `lib/features/clientes/renovar_dialog.dart` (2 date pickers)
- `lib/features/dashboard/dashboard_screen.dart` (por cobrar, badge, filtro Inactivos)
- `lib/features/clientes/cliente_detalle_screen.dart` (no mostrar deuda si vencido)
- `lib/models/cliente_estatus.dart` (getter opcional `vencido`)

---

## Cambio 1 — Base de datos (`supabase/schema.sql` + Supabase SQL Editor)

No se agregan columnas. Solo se redefinen dos vistas y un trigger con
`create or replace`, así que es seguro re-correr sobre la base existente.
Editar `schema.sql` para dejarlo como fuente de verdad **y** pegar los mismos
bloques en el SQL Editor de Supabase.

### 1a. `v_cliente_estatus` — nuevo estatus "Vencido"

Agregar una rama `Vencido` en el `case`, con prioridad justo después de "Sin plan"
y **antes** de las ramas de pago (para que un vencido no se muestre como deudor):

```sql
create or replace view v_cliente_estatus with (security_invoker = true) as
select
  c.id as cliente_id, c.numero_membresia, c.nombre, c.apellido,
  c.cedula, c.telefono, c.activo, c.bloque_id, c.observaciones,
  b.hora::text as bloque_hora,
  s.id as suscripcion_id, p.nombre as plan, p.tipo_duracion,
  s.fecha_inicio, s.fecha_fin, s.monto_total_usd,
  coalesce(sum(pg.monto_usd),0)                          as pagado_usd,
  s.monto_total_usd - coalesce(sum(pg.monto_usd),0)      as saldo_usd,
  case
    when s.id is null                                      then 'Sin plan'
    when s.fecha_fin < current_date                        then 'Vencido'   -- NUEVO
    when coalesce(sum(pg.monto_usd),0) <= 0                then 'Pendiente por pagar'
    when coalesce(sum(pg.monto_usd),0) < s.monto_total_usd then 'Abonado (con deuda)'
    when p.tipo_duracion = 'mensual'                       then 'Mensual completo'
    else 'Semanal completo'
  end as estatus
from clientes c
left join bloques_horarios b on b.id = c.bloque_id
left join lateral (
  select * from suscripciones s2
  where s2.cliente_id = c.id and s2.activa = true
  order by s2.fecha_inicio desc limit 1
) s on true
left join planes p on p.id = s.plan_id
left join pagos pg on pg.suscripcion_id = s.id
group by c.id, b.hora, s.id, p.id, p.nombre, p.tipo_duracion,
         s.fecha_inicio, s.fecha_fin, s.monto_total_usd;
```

> `saldo_usd` se deja como está (dato crudo). La regla "no quede debiendo" se aplica
> en la UI: el dashboard y las pantallas no contarán ni mostrarán deuda cuando el
> estatus sea `Vencido` (ver Cambios 5 y 7).

### 1b. Liberar el cupo de aforo de los vencidos

Un cliente ocupa cupo solo si tiene una suscripción **activa y no vencida**
(`fecha_fin >= current_date`). Hay que ajustar la vista de carga **y** el trigger
de aforo para que sean consistentes (si solo se cambia la vista, el trigger seguiría
bloqueando el cupo al asignar un nuevo miembro).

Vista:

```sql
create or replace view v_carga_bloques with (security_invoker = true) as
select b.id, b.hora, b.turno, b.cupo_max,
       count(c.id) filter (where c.activo and vig.ok) as ocupados,
       b.cupo_max - count(c.id) filter (where c.activo and vig.ok) as disponibles
from bloques_horarios b
left join clientes c on c.bloque_id = b.id
left join lateral (
  select true as ok
  from suscripciones s
  where s.cliente_id = c.id and s.activa = true and s.fecha_fin >= current_date
  limit 1
) vig on true
group by b.id order by b.hora;
```

Trigger de aforo (contar como ocupantes solo miembros con suscripción vigente):

```sql
create or replace function public.check_aforo_bloque()
returns trigger language plpgsql set search_path = '' as $$
declare v_cupo int; v_ocupados int;
begin
  if new.bloque_id is null then return new; end if;
  select cupo_max into v_cupo from public.bloques_horarios where id = new.bloque_id for update;
  select count(*) into v_ocupados
  from public.clientes c
  where c.bloque_id = new.bloque_id
    and c.activo = true
    and c.id <> coalesce(new.id, gen_random_uuid())
    and exists (
      select 1 from public.suscripciones s
      where s.cliente_id = c.id and s.activa = true and s.fecha_fin >= current_date
    );
  if v_ocupados >= v_cupo then
    raise exception 'Bloque lleno: cupo máximo % alcanzado', v_cupo;
  end if;
  return new;
end; $$;
```

(El trigger `trg_aforo_bloque` no cambia; solo se re-crea la función.)

> **Nota de riesgo:** esta parte es la más delicada del plan porque toca la lógica
> de cupo. Verificar en pruebas que un miembro vencido deja libre su bloque y que se
> puede asignar un nuevo miembro a ese cupo.

---

## Cambio 2 — Colores morados (`lib/core/theme.dart`)

### 2a. Agregar tokens en `OlympoColors` (tema oscuro y claro)

```dart
// Morado — estatus "Vencido" / inactivo
static const darkPurple     = Color(0xFF9F7AEA);
static const darkPurpleSoft = Color(0x229F7AEA);
static const darkPurpleText = Color(0xFFB794F6);

static const lightPurple     = Color(0xFF7C3AED);
static const lightPurpleSoft = Color(0x1F7C3AED);
static const lightPurpleText = Color(0xFF6B46C1);
```

### 2b. Mapear "Vencido" en `OlympoStatus`

Agregar la rama antes del catch-all `_`:

```dart
static Color color(String estatus, {bool dark = true}) => switch (estatus) {
  'Mensual completo' || 'Semanal completo' =>
      dark ? OlympoColors.darkOkText   : OlympoColors.lightOkText,
  'Abonado (con deuda)' =>
      dark ? OlympoColors.darkWarnText : OlympoColors.lightWarnText,
  'Vencido' =>
      dark ? OlympoColors.darkPurpleText : OlympoColors.lightPurpleText,  // NUEVO
  _ =>
      dark ? OlympoColors.darkBadText  : OlympoColors.lightBadText,
};

static Color bg(String estatus, {bool dark = true}) => switch (estatus) {
  'Mensual completo' || 'Semanal completo' =>
      dark ? OlympoColors.darkOkSoft   : OlympoColors.lightOkSoft,
  'Abonado (con deuda)' =>
      dark ? OlympoColors.darkWarnSoft : OlympoColors.lightWarnSoft,
  'Vencido' =>
      dark ? OlympoColors.darkPurpleSoft : OlympoColors.lightPurpleSoft,  // NUEVO
  _ =>
      dark ? OlympoColors.darkBadSoft  : OlympoColors.lightBadSoft,
};
```

> Los badges (`_EstatusBadge` en dashboard y detalle) ya usan `OlympoStatus.color/bg`
> y el label cae por defecto en `_ => estatus`, así que mostrarán "Vencido" en morado
> sin más cambios.

---

## Cambio 3 — Repositorio de pagos (`lib/data/pagos_repository.dart`)

Agregar parámetro opcional `fechaPago` a `registrar`:

```dart
Future<Pago> registrar({
  required String clienteId,
  String? suscripcionId,
  required String moneda,
  required double monto,
  double? tasaCambio,
  required double montoUsd,
  required String metodo,
  String? referencia,
  String? observaciones,
  DateTime? fechaPago,           // NUEVO
}) async {
  final uid = supabase.auth.currentUser?.id;
  final row = await supabase.from('pagos').insert({
    'cliente_id': clienteId,
    'suscripcion_id': ?suscripcionId,
    'moneda': moneda,
    'monto': monto,
    'tasa_cambio': ?tasaCambio,
    'monto_usd': montoUsd,
    'metodo': metodo,
    if (referencia != null && referencia.isNotEmpty) 'referencia': referencia,
    if (observaciones != null && observaciones.isNotEmpty)
      'observaciones': observaciones,
    if (fechaPago != null)
      'fecha_pago': fechaPago.toIso8601String().substring(0, 10),   // NUEVO
    'registrado_por': ?uid,
  }).select().single();
  return Pago.fromMap(row);
}
```

`suscripciones_repository.renovar` **ya** acepta `fechaInicio` — no requiere cambios.

---

## Cambio 4 — Formulario de nuevo cliente (`cliente_form_screen.dart`)

### 4a. Estado de fechas

Agregar junto a los demás campos del State:

```dart
DateTime _fechaInicio = DateTime.now();
DateTime _fechaPago = DateTime.now();
```

### 4b. Dos selectores de fecha en la sección "Plan y primer pago"

Dentro del bloque `if (_esNuevo) ...`, añadir (p. ej. después del monto total y
antes/junto al toggle de moneda) dos campos tipo "date picker". Usar `showDatePicker`
y mostrar el valor con `formatDate` (importar `../../core/formatters.dart`). Sugerido
como fila en escritorio / columna en móvil:

```dart
_dateField(
  label: 'Fecha de inicio del plan',
  value: _fechaInicio,
  onPick: (d) => setState(() => _fechaInicio = d),
),
_dateField(
  label: 'Fecha de pago',
  value: _fechaPago,
  onPick: (d) => setState(() => _fechaPago = d),
),
```

Helper a agregar en el State (estilo consistente con `_field`):

```dart
Widget _dateField({
  required String label,
  required DateTime value,
  required ValueChanged<DateTime> onPick,
}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: value,
            firstDate: DateTime(2020),
            lastDate: DateTime(2100),
          );
          if (picked != null) onPick(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          ),
          child: Text(formatDate(value)),
        ),
      ),
    );
```

### 4c. Pasar las fechas al guardar

En `_guardar`, modo `_esNuevo`:

```dart
final susc = await suscRepo.renovar(
  clienteId: cliente.id,
  planId: _planSel!.id,
  montoTotalUsd: monto,
  fechaInicio: _fechaInicio,          // NUEVO
);
...
await ref.read(pagosRepositoryProvider).registrar(
  clienteId: cliente.id,
  suscripcionId: susc.id,
  moneda: _moneda,
  monto: pagoMonto,
  tasaCambio: tasa,
  montoUsd: montoUsd,
  metodo: _metodo,
  referencia: _refCtrl.text.trim(),
  fechaPago: _fechaPago,              // NUEVO
);
```

---

## Cambio 5 — Diálogo de renovación (`renovar_dialog.dart`)

Este es el flujo para "ponerle nueva fecha de inicio" a un vencido (ya se abre desde
el botón **Renovar** en el detalle del cliente).

- Agregar estado `DateTime _fechaInicio = DateTime.now();` y
  `DateTime _fechaPago = DateTime.now();`.
- Agregar dos selectores de fecha (mismo patrón `showDatePicker` + `InputDecorator`
  + `formatDate`) dentro del formulario del diálogo: "Fecha de inicio" y "Fecha de pago".
- En `_guardar`, pasar `fechaInicio: _fechaInicio` a `suscRepo.renovar(...)` y
  `fechaPago: _fechaPago` a `pagosRepository.registrar(...)`.

---

## Cambio 6 — Modelo (`lib/models/cliente_estatus.dart`) — opcional

Agregar un getter de conveniencia:

```dart
bool get vencido => estatus == 'Vencido';
```

Úsese en las condiciones de UI de los cambios 7 para mayor legibilidad.

---

## Cambio 7 — Dashboard (`dashboard_screen.dart`)

### 7a. "Por cobrar" no cuenta a los vencidos

En el cálculo de `porCobrarMonto`, excluir vencidos:

```dart
final porCobrarMonto = allClientes.fold<double>(
    0, (s, c) => s + (c.estatus != 'Vencido' && c.saldoUsd > 0.01 ? c.saldoUsd : 0));
```

### 7b. La fila del miembro no muestra deuda si está vencido

En `_MemberRow`, la condición del saldo pasa de `if (c.saldoUsd > 0.01)` a:

```dart
if (c.estatus != 'Vencido' && c.saldoUsd > 0.01) ...[
```

(El badge morado ya sale solo vía `OlympoStatus`.)

### 7c. Opción "Inactivos" en el filtro

> Depende del filtro de `plan-dashboard-filtro-plan.md`.

- Extender el enum: `enum PlanFilter { todos, mensual, semanal, inactivo }`.
- Agregar el item al `PopupMenuButton`:
  `PopupMenuItem(value: PlanFilter.inactivo, child: Text('Inactivos'))`.
- Extender la función de filtrado:
  ```dart
  PlanFilter.inactivo => list.where((c) => c.estatus == 'Vencido').toList(),
  ```

Los vencidos siguen visibles en "Todos" (decisión tomada); "Inactivos" solo los aísla.

---

## Cambio 8 — Detalle del cliente (`cliente_detalle_screen.dart`)

Para un cliente `Vencido`, no enfatizar deuda y guiar a renovar:

- En la fila "Saldo pendiente" (`_InfoRow('Saldo pendiente', ...)`), si el estatus es
  `Vencido`, mostrar `'—'` en vez del monto y sin el `highlight: 'bad'`
  (o simplemente ocultar esa fila para vencidos).
- Asegurar que el botón **Renovar** quede visible/prominente para vencidos
  (ya existe; solo verificar que aparece — depende de `estatus.suscripcionId != null`,
  que sigue siendo true para un vencido).

---

## Verificación

1. Correr el SQL de `schema.sql` (bloques 1a y 1b) en el SQL Editor de Supabase.
2. `flutter analyze` sin errores.
3. En Chrome (móvil <768px y escritorio):
   - **Nuevo cliente**: aparecen "Fecha de inicio" y "Fecha de pago"; elegir una
     fecha de inicio pasada de más de un mes (plan mensual) → el cliente queda
     inmediatamente en **Vencido** (badge morado).
   - **Vencido en dashboard**: badge morado, NO muestra saldo/deuda, y NO suma al KPI
     "Por cobrar".
   - **Filtro → Inactivos**: lista solo los vencidos; "Todos" los sigue mostrando.
   - **Renovar** (desde el detalle de un vencido): permite elegir nueva fecha de inicio
     y fecha de pago; tras renovar con fecha de inicio vigente, el cliente sale de
     Vencido y vuelve a su estatus normal.
   - **Aforo**: un miembro vencido libera su cupo; el bloque muestra un disponible más
     y se puede asignar un nuevo miembro a ese cupo.
   - **Detalle**: el "Saldo pendiente" no aparece como deuda para vencidos.

---

## Riesgos / notas

- La parte de **aforo (1b)** es la más delicada: vista y trigger deben quedar
  consistentes. Probar explícitamente el caso de reasignar un cupo liberado.
- No se borra ni altera `saldo_usd` en la BD; la regla "no quede debiendo" es de
  presentación (dashboard/detalle). Si en el futuro se quiere que el saldo de un
  vencido sea 0 a nivel de dato, se puede agregar una columna calculada en la vista.
- `fecha_inicio` ahora puede ser pasada o futura; el trigger `set_fecha_fin` calcula
  `fecha_fin` correctamente en ambos casos.
- Ejecutar **después** del plan del filtro (`plan-dashboard-filtro-plan.md`).
