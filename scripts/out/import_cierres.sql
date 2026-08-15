-- Cierres de caja históricos — generado por scripts/import_xlsx.py
-- Opcional: córrelo DESPUÉS de import.sql. Las dos sentencias son
-- idempotentes por separado, así que no necesitan transacción.
insert into cierres_caja (fecha, total_usd, total_ves,
                          total_consolidado_usd, cantidad_pagos)
select v.fecha, v.usd, v.ves, v.usd + v.ves,
       (select count(*) from pagos p where p.fecha_pago = v.fecha)
from (values
  ('2026-07-13'::date, 25.0::numeric, 0::numeric),
  ('2026-07-14'::date, 50.0::numeric, 10.0::numeric),
  ('2026-07-15'::date, 45.0::numeric, 80.0::numeric),
  ('2026-07-16'::date, 40.0::numeric, 40.0::numeric),
  ('2026-07-17'::date, 25.0::numeric, 105.0::numeric),
  ('2026-07-18'::date, 0::numeric, 0::numeric),
  ('2026-07-19'::date, 0::numeric, 0::numeric),
  ('2026-07-20'::date, 15.0::numeric, 25.0::numeric),
  ('2026-07-21'::date, 30.0::numeric, 60.0::numeric),
  ('2026-07-22'::date, 40.0::numeric, 20.0::numeric),
  ('2026-07-23'::date, 35.0::numeric, 5.0::numeric),
  ('2026-07-24'::date, 0::numeric, 60.0::numeric),
  ('2026-07-25'::date, 0::numeric, 0::numeric),
  ('2026-07-26'::date, 0::numeric, 0::numeric)
) as v(fecha, usd, ves)
where not exists (select 1 from cierres_caja c where c.fecha = v.fecha);

-- Enlazar los pagos de esas fechas, para que cerrar_caja() no vuelva
-- a cerrarlas.
update pagos p set cierre_caja_id = c.id
from cierres_caja c
where c.fecha = p.fecha_pago and p.cierre_caja_id is null;
