-- Diagnóstico: ¿la base de Supabase coincide con supabase/schema.sql?
-- Sólo lee. Pégalo en el SQL Editor y revisa la columna "estado".

with esperado(tipo, nombre) as (values
  ('tabla',   'perfiles'),
  ('tabla',   'bloques_horarios'),
  ('tabla',   'clientes'),
  ('tabla',   'planes'),
  ('tabla',   'suscripciones'),
  ('tabla',   'pagos'),
  ('tabla',   'cierres_caja'),
  ('tabla',   'registro_recepcion'),
  ('vista',   'v_cliente_estatus'),
  ('vista',   'v_vencimientos'),
  ('vista',   'v_carga_bloques'),
  ('vista',   'v_registro_recepcion'),
  ('funcion', 'mi_rol'),
  ('funcion', 'cerrar_caja'),
  ('funcion', 'calcular_fecha_fin'),
  ('funcion', 'set_fecha_fin'),
  ('funcion', 'check_aforo_bloque'),
  ('secuencia', 'seq_membresia')
)
select e.tipo, e.nombre,
       case when x.existe then '✅ existe' else '❌ FALTA' end as estado
from esperado e
cross join lateral (
  select exists (
    select 1 from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relname = e.nombre
      and c.relkind = case e.tipo when 'tabla' then 'r'
                                  when 'vista' then 'v'
                                  when 'secuencia' then 'S' end
    union all
    select 1 from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where e.tipo = 'funcion' and n.nspname = 'public' and p.proname = e.nombre
  ) as existe
) x
order by e.tipo, e.nombre;

-- Cuántos datos hay ya cargados (para saber si la base está vacía).
select 'clientes' as tabla, count(*) from clientes
union all select 'suscripciones', count(*) from suscripciones
union all select 'pagos',         count(*) from pagos
union all select 'cierres_caja',  count(*) from cierres_caja
union all select 'perfiles',      count(*) from perfiles;

-- Bloques horarios sembrados.
select to_char(hora, 'HH24:MI') as hora, turno, cupo_max from bloques_horarios
order by hora;
