-- Corrección de cédulas placeholder — scripts/import_xlsx.py
-- Córrelo ANTES de import.sql, si ya hiciste una carga con el esquema
-- viejo (SIN-CED-001, SIN-CED-002…).
--
-- Es una sola sentencia y sólo renombra cuando es seguro hacerlo:
--   · el nombre corresponde a UN solo registro placeholder, y
--   · la cédula destino todavía está libre.
-- Si algo no cumple eso lo deja intacto y te lo muestra abajo, porque
-- significa que hay dos registros de la misma persona y hay que decidir
-- a mano cuál se queda.
-- Re-ejecutarlo es inofensivo.

update clientes c
set cedula = m.nueva
from (values
  ('Leida', 'Carrero', 'SIN-CED-CARRERO-LEIDA'),
  ('Maria Virginia', 'Carrero', 'SIN-CED-CARRERO-MARIA-VIRGINIA'),
  ('Roxana', 'Carrero', 'SIN-CED-CARRERO-ROXANA'),
  ('Sofia Antonella', 'Carrero', 'SIN-CED-CARRERO-SOFIA-ANTONELLA'),
  ('Isabella', 'Castro', 'SIN-CED-CASTRO-ISABELLA'),
  ('Neiker', 'Castro', 'SIN-CED-CASTRO-NEIKER'),
  ('Anyeli', 'Contreras', 'SIN-CED-CONTRERAS-ANYELI'),
  ('Brismeidy', 'Contreras', 'SIN-CED-CONTRERAS-BRISMEIDY'),
  ('Genesis', 'Contreras', 'SIN-CED-CONTRERAS-GENESIS'),
  ('Glenda', 'Contreras', 'SIN-CED-CONTRERAS-GLENDA'),
  ('Maria Jose', 'Contreras', 'SIN-CED-CONTRERAS-MARIA-JOSE'),
  ('Maricela', 'Contreras', 'SIN-CED-CONTRERAS-MARICELA'),
  ('Yoleida', 'Fernández', 'SIN-CED-FERNANDEZ-YOLEIDA'),
  ('Adela', 'Gonzalez', 'SIN-CED-GONZALEZ-ADELA'),
  ('Luzmari', 'Guerra', 'SIN-CED-GUERRA-LUZMARI'),
  ('Felicia', 'Guerrero', 'SIN-CED-GUERRERO-FELICIA'),
  ('Antoni', 'Marquez', 'SIN-CED-MARQUEZ-ANTONI'),
  ('Daniela', 'Marquez', 'SIN-CED-MARQUEZ-DANIELA'),
  ('Niris', 'Molina', 'SIN-CED-MOLINA-NIRIS'),
  ('Yenifer', 'Molina', 'SIN-CED-MOLINA-YENIFER'),
  ('Marina', 'Mora', 'SIN-CED-MORA-MARINA'),
  ('Alexander', 'Peña', 'SIN-CED-PENA-ALEXANDER'),
  ('Nellymar', 'Ramirez', 'SIN-CED-RAMIREZ-NELLYMAR'),
  ('Olga', 'Sanchez', 'SIN-CED-SANCHEZ-OLGA'),
  ('Yoselin', 'Sanchez', 'SIN-CED-SANCHEZ-YOSELIN'),
  ('Eduar "Bam Bam"', 'Sierra', 'SIN-CED-SIERRA-EDUAR-BAM-BAM'),
  ('Anyoelis', 'Torrealba', 'SIN-CED-TORREALBA-ANYOELIS'),
  ('Maira', 'Velazco', 'SIN-CED-VELAZCO-MAIRA'),
  ('Migleily', 'Velazco', 'SIN-CED-VELAZCO-MIGLEILY'),
  ('Marbelis', 'Zambrano', 'SIN-CED-ZAMBRANO-MARBELIS'),
  ('Dariany', 'molina', 'SIN-CED-MOLINA-DARIANY'),
  ('Sara Karina', 'sanchez', 'SIN-CED-SANCHEZ-SARA-KARINA')
) as m(nombre, apellido, nueva)
where c.nombre = m.nombre
  and c.apellido = m.apellido
  and c.cedula like 'SIN-CED-%'
  and c.cedula <> m.nueva
  -- la cédula destino tiene que estar libre
  and not exists (select 1 from clientes c2 where c2.cedula = m.nueva)
  -- y ese nombre tiene que corresponder a un único placeholder
  and 1 = (select count(*) from clientes c3
           where c3.nombre = m.nombre and c3.apellido = m.apellido
             and c3.cedula like 'SIN-CED-%');

-- ── Diagnóstico ────────────────────────────────────────────────────
-- Personas repetidas en la base (mismo nombre y apellido, dos filas).
-- Lo que salga aquí hay que unificarlo a mano.
select c.nombre, c.apellido, count(*) as registros,
       string_agg(c.cedula, '  |  ' order by c.cedula) as cedulas,
       string_agg(c.numero_membresia::text, '  |  '
                  order by c.cedula) as membresias
from clientes c
group by c.nombre, c.apellido
having count(*) > 1
order by c.apellido, c.nombre;

-- Placeholders que quedaron sin migrar al esquema nuevo.
select cedula, nombre, apellido, numero_membresia
from clientes
where cedula ~ '^SIN-CED-[0-9]+$'
order by apellido, nombre;
