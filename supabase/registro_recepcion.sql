-- ============================================================
-- GYM OLYMPO — Migración: auditoría de recepción en la nube
-- Aplicar en Supabase SQL Editor para sincronizar `registro_recepcion`
-- desde la base local (`olympo_puerta/base/push-nube.sh`).
-- ============================================================

create table if not exists public.registro_recepcion (
  id              uuid primary key default gen_random_uuid(),
  created_at      timestamptz not null default clock_timestamp(),
  operador_nombre text not null,
  accion          text not null
                    check (accion in (
                      'dejar_pasar', 'autorizar', 'cambiar_plan',
                      'cobrar', 'anular_pago', 'alta', 'actualizar'
                    )),
  cliente_id      uuid references public.clientes(id) on delete set null,
  suscripcion_id  uuid references public.suscripciones(id) on delete set null,
  pago_id         uuid references public.pagos(id) on delete set null,
  detalle         text not null default ''
);

create index if not exists registro_recepcion_fecha_idx
  on public.registro_recepcion(created_at desc);

create index if not exists registro_recepcion_cliente_idx
  on public.registro_recepcion(cliente_id, created_at desc);

create or replace view public.v_registro_recepcion
  with (security_invoker = true) as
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
  from public.registro_recepcion r
  left join public.clientes c on c.id = r.cliente_id;

alter table public.registro_recepcion enable row level security;

do $$ begin
  if not exists (
    select 1 from pg_policies
    where tablename = 'registro_recepcion'
      and policyname = 'admin_all_registro_recepcion'
  ) then
    create policy admin_all_registro_recepcion on public.registro_recepcion
      for all using (public.mi_rol() in ('admin','super_admin'))
      with check (public.mi_rol() in ('admin','super_admin'));
  end if;
end $$;
