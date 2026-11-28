-- ============================================================
-- GYM OLYMPO — Esquema completo (Fase 1: Admin)
-- Aplicar en Supabase SQL Editor
-- ============================================================

-- ── 3.1 Roles y perfiles ────────────────────────────────────
create type rol_usuario as enum ('super_admin', 'admin', 'usuario');

create table if not exists perfiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  rol         rol_usuario not null default 'usuario',
  nombre      text,
  created_at  timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.perfiles (id, rol) values (new.id, 'usuario')
  on conflict (id) do nothing;
  return new;
end; $$;

revoke execute on function public.handle_new_user() from anon, authenticated, public;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.mi_rol()
returns rol_usuario language sql stable security definer set search_path = '' as $$
  select rol from public.perfiles where id = auth.uid();
$$;

revoke execute on function public.mi_rol() from anon, public;
grant execute on function public.mi_rol() to authenticated;

-- ── 3.2 Bloques horarios ────────────────────────────────────
create table if not exists bloques_horarios (
  id        uuid primary key default gen_random_uuid(),
  hora      time not null unique,
  turno     text not null check (turno in ('mañana','tarde_noche')),
  cupo_max  int  not null default 12,
  activo    boolean not null default true
);

insert into bloques_horarios (hora, turno) values
  ('06:00','mañana'), ('07:00','mañana'),
  ('16:00','tarde_noche'), ('17:00','tarde_noche'), ('18:15','tarde_noche')
on conflict (hora) do nothing;

-- ── 3.3 Clientes ────────────────────────────────────────────
create sequence if not exists seq_membresia start 10;

create table if not exists clientes (
  id               uuid primary key default gen_random_uuid(),
  numero_membresia int unique not null default nextval('seq_membresia'),
  nombre           text not null,
  apellido         text not null,
  cedula           text unique not null,
  telefono         text not null,
  correo           text not null,
  bloque_id        uuid references bloques_horarios(id),
  perfil_id        uuid references perfiles(id),
  observaciones    text,
  activo           boolean not null default true,
  created_at       timestamptz not null default now()
);

create unique index if not exists clientes_cedula_idx on clientes(cedula);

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

drop trigger if exists trg_aforo_bloque on clientes;
create trigger trg_aforo_bloque
  before insert or update of bloque_id, activo on clientes
  for each row execute function public.check_aforo_bloque();

-- ── 3.4 Planes y suscripciones ──────────────────────────────
create table if not exists planes (
  id            uuid primary key default gen_random_uuid(),
  nombre        text not null,
  tipo_duracion text not null check (tipo_duracion in ('mensual','semanal_fija')),
  precio_usd    numeric(10,2) not null default 0,
  activo        boolean not null default true
);

insert into planes (nombre, tipo_duracion, precio_usd) values
  ('Mensual','mensual', 0),
  ('Semanal','semanal_fija', 0)
on conflict do nothing;

create or replace function public.calcular_fecha_fin(p_inicio date, p_tipo text)
returns date language plpgsql immutable set search_path = '' as $$
declare v_isodow int;
begin
  if p_tipo = 'mensual' then
    return (p_inicio + interval '1 month')::date;
  elsif p_tipo = 'semanal_fija' then
    v_isodow := extract(isodow from p_inicio);
    if v_isodow = 7 then return p_inicio + 6;
    else return p_inicio + (6 - v_isodow); end if;
  end if;
  return p_inicio;
end; $$;

create table if not exists suscripciones (
  id              uuid primary key default gen_random_uuid(),
  cliente_id      uuid not null references clientes(id) on delete cascade,
  plan_id         uuid not null references planes(id),
  fecha_inicio    date not null default current_date,
  fecha_fin       date not null,
  monto_total_usd numeric(10,2) not null,
  activa          boolean not null default true,
  created_at      timestamptz not null default now()
);

create or replace function public.set_fecha_fin()
returns trigger language plpgsql set search_path = '' as $$
declare v_tipo text;
begin
  if new.fecha_fin is null then
    select tipo_duracion into v_tipo from public.planes where id = new.plan_id;
    new.fecha_fin := public.calcular_fecha_fin(new.fecha_inicio, v_tipo);
  end if;
  return new;
end; $$;

drop trigger if exists trg_set_fecha_fin on suscripciones;
create trigger trg_set_fecha_fin
  before insert on suscripciones
  for each row execute function public.set_fecha_fin();

-- ── 3.5 Pagos y cierre de caja ──────────────────────────────
create table if not exists cierres_caja (
  id                    uuid primary key default gen_random_uuid(),
  fecha                 date not null,
  total_usd             numeric(12,2) not null default 0,
  total_ves             numeric(14,2) not null default 0,
  total_consolidado_usd numeric(12,2) not null default 0,
  cantidad_pagos        int not null default 0,
  cerrado_por           uuid references perfiles(id),
  cerrado_at            timestamptz not null default now()
);

create table if not exists pagos (
  id             uuid primary key default gen_random_uuid(),
  suscripcion_id uuid references suscripciones(id) on delete set null,
  cliente_id     uuid not null references clientes(id),
  fecha_pago     date not null default current_date,
  moneda         text not null check (moneda in ('VES','USD')),
  monto          numeric(14,2) not null,
  tasa_cambio    numeric(14,4),
  monto_usd      numeric(12,2) not null,
  metodo         text not null check (metodo in ('efectivo','transferencia','pago_movil','otro')),
  referencia     text,
  observaciones  text,
  cierre_caja_id uuid references cierres_caja(id),
  registrado_por uuid references perfiles(id),
  created_at     timestamptz not null default now(),
  constraint chk_tasa check (moneda = 'USD' or tasa_cambio is not null)
);

create or replace function public.cerrar_caja(p_fecha date)
returns public.cierres_caja language plpgsql security definer set search_path = '' as $$
declare v_cierre public.cierres_caja;
begin
  insert into public.cierres_caja (fecha, total_usd, total_ves, total_consolidado_usd, cantidad_pagos, cerrado_por)
  select p_fecha,
         coalesce(sum(monto) filter (where moneda='USD'),0),
         coalesce(sum(monto) filter (where moneda='VES'),0),
         coalesce(sum(monto_usd),0),
         count(*), auth.uid()
  from public.pagos where fecha_pago = p_fecha and cierre_caja_id is null
  returning * into v_cierre;

  update public.pagos set cierre_caja_id = v_cierre.id
  where fecha_pago = p_fecha and cierre_caja_id is null;

  return v_cierre;
end; $$;

revoke execute on function public.cerrar_caja(date) from anon, public;
grant execute on function public.cerrar_caja(date) to authenticated;

-- ── 3.5b Auditoría de recepción ─────────────────────────────
create table if not exists registro_recepcion (
  id              uuid primary key default gen_random_uuid(),
  created_at      timestamptz not null default clock_timestamp(),
  operador_nombre text not null,
  accion          text not null
                    check (accion in (
                      'dejar_pasar', 'autorizar', 'cambiar_plan',
                      'cobrar', 'anular_pago', 'alta', 'actualizar'
                    )),
  cliente_id      uuid references clientes(id) on delete set null,
  suscripcion_id  uuid references suscripciones(id) on delete set null,
  pago_id         uuid references pagos(id) on delete set null,
  detalle         text not null default ''
);

create index if not exists registro_recepcion_fecha_idx
  on registro_recepcion(created_at desc);

create index if not exists registro_recepcion_cliente_idx
  on registro_recepcion(cliente_id, created_at desc);

-- ── 3.6 Vistas derivadas ────────────────────────────────────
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
    when s.id is null                                           then 'Sin plan'
    when s.fecha_fin < current_date                             then 'Vencido'
    when coalesce(sum(pg.monto_usd),0) <= 0                     then 'Pendiente por pagar'
    when coalesce(sum(pg.monto_usd),0) < s.monto_total_usd      then 'Abonado (con deuda)'
    when p.tipo_duracion = 'mensual'                            then 'Mensual completo'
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

create or replace view v_vencimientos with (security_invoker = true) as
select c.numero_membresia, c.nombre, c.apellido, c.cedula, c.telefono,
       p.nombre as plan, s.fecha_fin,
       s.fecha_fin - current_date as dias_restantes
from suscripciones s
join clientes c on c.id = s.cliente_id
join planes p on p.id = s.plan_id
where s.activa = true
  and s.fecha_fin between current_date and current_date + 4
order by s.fecha_fin;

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

create or replace view v_registro_recepcion with (security_invoker = true) as
select r.id,
       r.created_at,
       r.operador_nombre,
       r.accion,
       r.cliente_id,
       c.numero_membresia,
       c.nombre,
       c.apellido,
       c.cedula,
       r.suscripcion_id,
       r.pago_id,
       r.detalle
  from registro_recepcion r
  left join clientes c on c.id = r.cliente_id;

-- ── 3.7 RLS ─────────────────────────────────────────────────
alter table clientes           enable row level security;
alter table suscripciones      enable row level security;
alter table pagos              enable row level security;
alter table cierres_caja       enable row level security;
alter table bloques_horarios   enable row level security;
alter table planes             enable row level security;
alter table perfiles           enable row level security;
alter table registro_recepcion enable row level security;

do $$ begin
  -- clientes
  if not exists (select 1 from pg_policies where tablename='clientes' and policyname='admin_all_clientes') then
    create policy admin_all_clientes on clientes
      for all using (public.mi_rol() in ('admin','super_admin'))
      with check (public.mi_rol() in ('admin','super_admin'));
  end if;
  -- suscripciones
  if not exists (select 1 from pg_policies where tablename='suscripciones' and policyname='admin_all_suscripciones') then
    create policy admin_all_suscripciones on suscripciones
      for all using (public.mi_rol() in ('admin','super_admin'))
      with check (public.mi_rol() in ('admin','super_admin'));
  end if;
  -- pagos
  if not exists (select 1 from pg_policies where tablename='pagos' and policyname='admin_all_pagos') then
    create policy admin_all_pagos on pagos
      for all using (public.mi_rol() in ('admin','super_admin'))
      with check (public.mi_rol() in ('admin','super_admin'));
  end if;
  -- cierres_caja
  if not exists (select 1 from pg_policies where tablename='cierres_caja' and policyname='admin_all_cierres') then
    create policy admin_all_cierres on cierres_caja
      for all using (public.mi_rol() in ('admin','super_admin'))
      with check (public.mi_rol() in ('admin','super_admin'));
  end if;
  -- bloques_horarios
  if not exists (select 1 from pg_policies where tablename='bloques_horarios' and policyname='admin_all_bloques') then
    create policy admin_all_bloques on bloques_horarios
      for all using (public.mi_rol() in ('admin','super_admin'))
      with check (public.mi_rol() in ('admin','super_admin'));
  end if;
  -- planes
  if not exists (select 1 from pg_policies where tablename='planes' and policyname='admin_all_planes') then
    create policy admin_all_planes on planes
      for all using (public.mi_rol() in ('admin','super_admin'))
      with check (public.mi_rol() in ('admin','super_admin'));
  end if;
  -- perfiles: propio o admin
  if not exists (select 1 from pg_policies where tablename='perfiles' and policyname='perfil_propio') then
    create policy perfil_propio on perfiles
      for select using (id = auth.uid() or public.mi_rol() in ('admin','super_admin'));
  end if;
  -- registro_recepcion
  if not exists (select 1 from pg_policies where tablename='registro_recepcion' and policyname='admin_all_registro_recepcion') then
    create policy admin_all_registro_recepcion on registro_recepcion
      for all using (public.mi_rol() in ('admin','super_admin'))
      with check (public.mi_rol() in ('admin','super_admin'));
  end if;
end $$;
