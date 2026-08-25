#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Carga masiva desde 'Registro Data GYM OLYMPO.xlsx' hacia GYM OLYMPO (Supabase).

A diferencia de import_csv.py (que sólo cargaba la suscripción vigente), este
script desnormaliza el historial completo: cada grupo de columnas repetido en la
hoja se convierte en una suscripción + su pago.

Uso:
    python3 scripts/import_xlsx.py                 # análisis + genera SQL
    python3 scripts/import_xlsx.py --xlsx <ruta>   # otra ruta de Excel
    python3 scripts/import_xlsx.py --out <dir>     # otro directorio de salida

Salidas (scripts/out/):
    import_data.json      estructura normalizada, auditable
    import.sql            carga idempotente, una sola transacción
    import_cierres.sql    cierres de caja históricos (opcional, se corre aparte)
    fix_placeholders.sql  renombra las cédulas SIN-CED-nnn de cargas viejas al
                          esquema estable derivado del nombre (una sola vez)

No requiere dependencias: lee el .xlsx con zipfile + ElementTree de la stdlib.
El SQL se pega en el SQL Editor de Supabase (corre como owner, salta RLS).
"""

import argparse
import json
import os
import re
import sys
import unicodedata
import zipfile
import xml.etree.ElementTree as ET
from collections import Counter
from dataclasses import dataclass, field, asdict
from datetime import date, timedelta

NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
NS_REL = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}"

DEFAULT_XLSX = "/home/abrahan/apps/Registro Data GYM OLYMPO.xlsx"
DEFAULT_OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")

PLAN_MENSUAL = "Mensual"
PLAN_SEMANAL = "Semanal"
DEFAULT_MENSUAL_USD = 20.0
DEFAULT_SEMANAL_USD = 5.0

# Horas de la hoja -> bloque real en bloques_horarios.
BLOQUE_ALIAS = {
    "06:10": "06:00",
    "17:30": "17:00",
    "18:00": "18:15",
}
# Bloques que la hoja usa y el schema.sql no siembra.
BLOQUES_NUEVOS = [("08:00", "mañana"), ("09:00", "mañana")]

# Marcas de la columna 'Pago' que NO son un pago.
NO_PAGO = {"no asit", "no asist", "---", "----", "---------", "debe", "n/a", "-"}


# ── Lectura del .xlsx sin dependencias ──────────────────────────────────────
def read_xlsx(path):
    """Devuelve {nombre_hoja: [ {col_idx: valor_str} ]} (0-indexado por columna)."""
    z = zipfile.ZipFile(path)

    shared = []
    if "xl/sharedStrings.xml" in z.namelist():
        root = ET.fromstring(z.read("xl/sharedStrings.xml"))
        for si in root:
            shared.append("".join(t.text or "" for t in si.iter(NS + "t")))

    wb = ET.fromstring(z.read("xl/workbook.xml"))
    rels = ET.fromstring(z.read("xl/_rels/workbook.xml.rels"))
    targets = {r.get("Id"): r.get("Target") for r in rels}

    def col_index(ref):
        letters = re.match(r"[A-Z]+", ref).group(0)
        n = 0
        for ch in letters:
            n = n * 26 + ord(ch) - 64
        return n - 1

    sheets = {}
    for sh in wb.iter(NS + "sheet"):
        target = targets[sh.get(NS_REL + "id")].lstrip("/").replace("xl/", "")
        root = ET.fromstring(z.read("xl/" + target))
        rows = []
        for r in root.iter(NS + "row"):
            cells = {}
            for c in r.iter(NS + "c"):
                v = c.find(NS + "v")
                if v is None:
                    inline = c.find(NS + "is")
                    val = ("".join(t.text or "" for t in inline.iter(NS + "t"))
                           if inline is not None else None)
                elif c.get("t") == "s":
                    val = shared[int(v.text)]
                else:
                    val = v.text
                if val not in (None, ""):
                    cells[col_index(c.get("r"))] = val
            rows.append(cells)
        sheets[sh.get("name")] = rows
    return sheets


# ── Normalización de valores ────────────────────────────────────────────────
def strip_accents(s):
    return "".join(c for c in unicodedata.normalize("NFD", s)
                   if unicodedata.category(c) != "Mn")


def norm_name(nombre, apellido):
    full = strip_accents(f"{nombre.strip()} {apellido.strip()}").lower()
    return re.sub(r"\s+", " ", full).strip()


def as_text(v):
    """Celda numérica de Excel -> texto sin notación científica."""
    if v is None:
        return ""
    s = str(v).strip()
    if re.fullmatch(r"-?\d+(\.\d+)?([eE][+-]?\d+)?", s):
        f = float(s)
        if f == int(f):
            return str(int(f))
    return s


def norm_cedula(v):
    digits = re.sub(r"\D", "", as_text(v))
    return digits if len(digits) >= 6 else ""


def norm_telefono(v):
    d = re.sub(r"\D", "", as_text(v))
    if len(d) == 10 and d[0] in "24":   # 4269013536 -> 04269013536
        d = "0" + d
    return d


# Ventana de fechas plausibles. Fuera de esto es un tipeo de la hoja (un serial
# con un dígito de más), no una fecha real: se descarta y se reporta.
FECHA_MIN = date(2024, 1, 1)
FECHA_MAX = date.today() + timedelta(days=400)

# Celdas de fecha descartadas por implausibles: (origen, columna, valor_leido).
ANOMALIAS_FECHA = []


def serial_to_date(v):
    """Serial de Excel (base 1899-12-30) -> date. None si no aplica."""
    s = as_text(v)
    if not s:
        return None
    if re.fullmatch(r"\d{3,6}(\.\d+)?", s):
        n = float(s)
        if 20000 < n < 60000:
            return date(1899, 12, 30) + timedelta(days=int(n))
    m = re.match(r"(\d{1,2})/(\d{1,2})/(\d{2,4})", s)
    if m:
        d, mo, y = int(m.group(1)), int(m.group(2)), int(m.group(3))
        y += 2000 if y < 100 else 0
        try:
            return date(y, mo, d)
        except ValueError:
            return None
    return None


def fecha_plausible(v, origen, columna):
    """serial_to_date + descarte de fechas imposibles, con reporte."""
    f = serial_to_date(v)
    if f is None:
        return None
    if FECHA_MIN <= f <= FECHA_MAX:
        return f
    ANOMALIAS_FECHA.append((origen, columna, f))
    return None


def norm_hora(v):
    """Fracción de día (0.75) o texto ('6:00 pm') -> 'HH:MM'. '' si no aplica."""
    s = as_text(v)
    if not s:
        return ""
    if re.fullmatch(r"0?\.\d+", s):
        mins = round(float(s) * 24 * 60)
        return f"{mins // 60:02d}:{mins % 60:02d}"
    s2 = re.sub(r"[^0-9:apm]", "", strip_accents(s.lower()))
    m = re.match(r"(\d{1,2}):?(\d{2})?(am|pm)?", s2)
    if not m:
        return ""
    h = int(m.group(1))
    mm = int(m.group(2) or 0)
    ampm = m.group(3)
    if ampm == "pm" and h != 12:
        h += 12
    if ampm == "am" and h == 12:
        h = 0
    return f"{h:02d}:{mm:02d}"


def to_bloque(hora):
    """'17:30' -> '17:00' (bloque real). '' si no hay hora."""
    if not hora:
        return ""
    return BLOQUE_ALIAS.get(hora, hora)


def parse_monto(v):
    s = as_text(v).replace(",", ".")
    m = re.search(r"\d+(\.\d+)?", s)
    return float(m.group(0)) if m else None


def clasificar_pago(v):
    """Columna 'Pago' -> 'USD' | 'VES' | None (no hubo pago)."""
    s = strip_accents(as_text(v).lower()).strip()
    if not s or s in NO_PAGO:
        return None
    if "bs" in s:
        return "VES"
    if "$" in s or "dol" in s:
        return "USD"
    return None


def es_deuda(v):
    return "debe" in strip_accents(as_text(v).lower())


def infer_metodo(texto):
    t = strip_accents((texto or "").lower())
    if any(b in t for b in ("bnc", "bbva", "banco", "transfer", "bdv", "provincial")):
        return "transferencia"
    if "movil" in t:
        return "pago_movil"
    return "efectivo"


# ── Modelo ──────────────────────────────────────────────────────────────────
@dataclass
class Periodo:
    """Una suscripción + (opcional) su pago."""
    plan: str
    fecha_inicio: date
    fecha_fin: object = None          # None -> lo calcula el trigger
    monto_total: float = 0.0
    fecha_pago: object = None
    moneda: object = None             # 'USD' | 'VES' | None (deuda)
    metodo: str = "efectivo"
    origen: str = ""                  # 'Mensuales fila 12 · grupo 2'


@dataclass
class Persona:
    nombre: str = ""
    apellido: str = ""
    cedula: str = ""
    cedula_placeholder: bool = False
    membresia: str = ""
    telefono: str = ""
    correo: str = ""
    hora: str = ""
    observaciones: str = ""
    periodos: list = field(default_factory=list)
    _key_name: str = ""


# ── Hoja Mensuales ──────────────────────────────────────────────────────────
COL_M = dict(n=0, membresia=1, nombre=2, apellido=3, cedula=4, telefono=5,
             correo=6, notas=7, hora=8)
GRUPOS_M = [9, 13, 17, 21]   # cada grupo: inicio, pago, tipo_pago, monto


def leer_mensuales(rows):
    personas = []
    for i, r in enumerate(rows[1:], start=2):
        nombre = as_text(r.get(COL_M["nombre"]))
        apellido = as_text(r.get(COL_M["apellido"]))
        if not nombre.strip() and not apellido.strip():
            continue
        notas = as_text(r.get(COL_M["notas"]))
        p = Persona(
            nombre=nombre.strip(), apellido=apellido.strip(),
            cedula=norm_cedula(r.get(COL_M["cedula"])),
            membresia=as_text(r.get(COL_M["membresia"])),
            telefono=norm_telefono(r.get(COL_M["telefono"])),
            correo=as_text(r.get(COL_M["correo"])).strip(),
            hora=to_bloque(norm_hora(r.get(COL_M["hora"]))),
            observaciones=notas.strip(),
        )
        for gi, g in enumerate(GRUPOS_M, start=1):
            origen = f"Mensuales fila {i} ({nombre} {apellido}) · grupo {gi}"
            f_ini = fecha_plausible(r.get(g), origen, "Fecha de Inicio")
            f_pag = fecha_plausible(r.get(g + 1), origen, "Fecha de pago")
            tipo = r.get(g + 2)
            monto = parse_monto(r.get(g + 3))
            if not (f_ini or f_pag or tipo or monto):
                continue
            moneda = clasificar_pago(tipo)
            inicio = f_ini or f_pag
            if not inicio:
                continue
            p.periodos.append(Periodo(
                plan=PLAN_MENSUAL,
                fecha_inicio=inicio,
                monto_total=monto or DEFAULT_MENSUAL_USD,
                fecha_pago=(f_pag or f_ini) if moneda else None,
                moneda=moneda,
                metodo=infer_metodo(notas),
                origen=origen,
            ))
        personas.append(p)
    return personas


# ── Hoja Semanales ──────────────────────────────────────────────────────────
COL_S = dict(n=0, nombre=1, apellido=2, cedula=3, telefono=4, correo=5)
SEM_INICIO_COL = 6
SEM_ANCHO = 3   # fecha_pago, tipo_pago, monto

RE_SEMANA = re.compile(
    r"(\d{1,2})/(\d{1,2})/(\d{2,4})\s*al\s*(\d{1,2})/(\d{1,2})/(\d{2,4})")


def _rango_semana(titulo):
    m = RE_SEMANA.search(titulo or "")
    if not m:
        return None, None
    d1, m1, y1, d2, m2, y2 = (int(x) for x in m.groups())
    y1 += 2000 if y1 < 100 else 0
    y2 += 2000 if y2 < 100 else 0
    try:
        return date(y1, m1, d1), date(y2, m2, d2)
    except ValueError:
        return None, None


def leer_semanales(rows):
    encabezado = rows[0] if rows else {}
    semanas = []   # (col, fecha_inicio, fecha_fin)
    for col in sorted(encabezado):
        titulo = as_text(encabezado[col])
        if titulo.lower().startswith("semana"):
            ini, fin = _rango_semana(titulo)
            if ini:
                semanas.append((col, ini, fin))

    personas = []
    for i, r in enumerate(rows[2:], start=3):
        nombre = as_text(r.get(COL_S["nombre"]))
        apellido = as_text(r.get(COL_S["apellido"]))
        if not nombre.strip() and not apellido.strip():
            continue
        p = Persona(
            nombre=nombre.strip(), apellido=apellido.strip(),
            cedula=norm_cedula(r.get(COL_S["cedula"])),
            telefono=norm_telefono(r.get(COL_S["telefono"])),
            correo=as_text(r.get(COL_S["correo"])).strip(),
        )
        for si, (col, ini, fin) in enumerate(semanas, start=1):
            origen = f"Semanales fila {i} ({nombre} {apellido}) · semana {si}"
            f_pag = fecha_plausible(r.get(col), origen, "Fecha de pago")
            tipo = r.get(col + 1)
            monto = parse_monto(r.get(col + 2))
            if not (f_pag or tipo or monto):
                continue
            moneda = clasificar_pago(tipo)
            if moneda is None and not es_deuda(tipo):
                continue          # 'No Asit' / '---' -> no hubo membresía
            p.periodos.append(Periodo(
                plan=PLAN_SEMANAL,
                fecha_inicio=ini,
                fecha_fin=fin,
                monto_total=monto or DEFAULT_SEMANAL_USD,
                fecha_pago=f_pag if moneda else None,
                moneda=moneda,
                origen=origen,
            ))
        personas.append(p)
    return personas


# ── Deduplicación entre y dentro de hojas ───────────────────────────────────
class UF:
    def __init__(self, n):
        self.p = list(range(n))

    def find(self, x):
        while self.p[x] != x:
            self.p[x] = self.p[self.p[x]]
            x = self.p[x]
        return x

    def union(self, a, b):
        ra, rb = self.find(a), self.find(b)
        if ra != rb:
            self.p[ra] = rb


def primero(vals):
    for v in vals:
        if v and str(v).strip():
            return str(v).strip()
    return ""


def fusionar(personas):
    """Une filas de la misma persona; devuelve (personas, conflictos)."""
    for p in personas:
        p._key_name = norm_name(p.nombre, p.apellido)

    # Cédula con más de un nombre distinto -> conflicto, se excluye.
    ced_names = {}
    for p in personas:
        if p.cedula:
            ced_names.setdefault(p.cedula, set()).add(p._key_name)
    conflict = {c for c, n in ced_names.items() if len(n) > 1}
    conflictos = [
        (c, sorted({f"{p.nombre} {p.apellido}" for p in personas if p.cedula == c}))
        for c in sorted(conflict)
    ]
    usables = [p for p in personas if p.cedula not in conflict]

    # Membresía repetida entre dos personas distintas: la hoja reusó el número.
    # NO sirve para fusionar (uniría a dos socios en uno solo), pero tampoco es
    # motivo para excluirlos: se ignora como clave y se reporta.
    memb_names = {}
    for p in usables:
        if p.membresia:
            memb_names.setdefault(p.membresia, set()).add(p._key_name)
    memb_ambiguas = {m for m, n in memb_names.items() if len(n) > 1}
    memb_repetidas = [
        (m, sorted({f"{p.nombre} {p.apellido}" for p in usables if p.membresia == m}))
        for m in sorted(memb_ambiguas, key=lambda x: (len(x), x))
    ]
    # El número queda sin dueño: lo asigna la secuencia.
    for p in usables:
        if p.membresia in memb_ambiguas:
            p.membresia = ""

    uf = UF(len(usables))
    for clave in ("cedula", "membresia", "_key_name"):
        idx = {}
        for i, p in enumerate(usables):
            v = getattr(p, clave)
            if v:
                idx.setdefault(v, []).append(i)
        for grupo in idx.values():
            for j in grupo[1:]:
                uf.union(grupo[0], j)

    comps = {}
    for i, p in enumerate(usables):
        comps.setdefault(uf.find(i), []).append(p)

    fusionadas = []
    for grupo in comps.values():
        base = Persona()
        base.nombre = primero([p.nombre for p in grupo])
        base.apellido = primero([p.apellido for p in grupo])
        base.cedula = primero([p.cedula for p in grupo])
        base.membresia = primero([p.membresia for p in grupo])
        base.telefono = primero([p.telefono for p in grupo])
        base.correo = primero([p.correo for p in grupo])
        base.hora = primero([p.hora for p in grupo])
        base.observaciones = primero([p.observaciones for p in grupo])
        base._key_name = grupo[0]._key_name
        for p in grupo:
            base.periodos.extend(p.periodos)
        base.periodos.sort(key=lambda x: x.fecha_inicio)
        fusionadas.append(base)

    # Placeholder para quien no tiene cédula. Se deriva del NOMBRE, no de la
    # posición en la lista: un correlativo (SIN-CED-001, -002…) se corre entero
    # en cuanto la hoja gana un socio nuevo, y al recargar le pegaría la cédula
    # de una persona a otra.
    usadas = {p.cedula for p in fusionadas if p.cedula}
    for p in sorted(fusionadas, key=lambda x: (x.apellido, x.nombre)):
        if p.cedula:
            continue
        base = re.sub(r"[^A-Z0-9]+", "-",
                      strip_accents(f"{p.apellido} {p.nombre}").upper()).strip("-")
        cand = f"SIN-CED-{base[:40]}"
        sufijo = 1
        while cand in usadas:
            sufijo += 1
            cand = f"SIN-CED-{base[:36]}-{sufijo}"
        p.cedula = cand
        p.cedula_placeholder = True
        usadas.add(cand)

    # Membresías duplicadas: sólo la primera conserva el número.
    vistas = set()
    for p in sorted(fusionadas, key=lambda x: (x.apellido, x.nombre)):
        if p.membresia:
            if p.membresia in vistas or not p.membresia.isdigit():
                p.membresia = ""
            else:
                vistas.add(p.membresia)

    fusionadas.sort(key=lambda p: (p.apellido, p.nombre))
    return fusionadas, conflictos, memb_repetidas


# ── Generación de SQL ───────────────────────────────────────────────────────
def q(v):
    """Literal SQL."""
    if v is None or v == "":
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return str(v)
    if isinstance(v, date):
        return f"'{v.isoformat()}'"
    return "'" + str(v).replace("'", "''") + "'"


def generar_sql(personas):
    out = []
    w = out.append
    w("-- Carga histórica GYM OLYMPO — generado por scripts/import_xlsx.py")
    w("-- Idempotente: re-ejecutarlo no duplica clientes, suscripciones ni pagos.")
    w("--")
    w("-- TODO va dentro de un solo bloque DO: así el SQL Editor de Supabase no")
    w("-- puede partirlo en sentencias sueltas (que es lo que mataba las tablas")
    w("-- temporales de staging), y la carga entera es atómica.")
    w("do $do$")
    w("begin")
    w("")
    w("-- Bloques horarios que la hoja usa y schema.sql no siembra.")
    vals = ", ".join(f"({q(h)}, {q(t)})" for h, t in BLOQUES_NUEVOS)
    w(f"insert into bloques_horarios (hora, turno) values {vals}")
    w("  on conflict (hora) do nothing;")
    w("")

    w("create temp table stg_cliente (")
    w("  cedula text primary key, membresia int, nombre text, apellido text,")
    w("  telefono text, correo text, hora text, observaciones text")
    w(") on commit drop;")
    w("insert into stg_cliente values")
    filas = []
    for p in personas:
        memb = int(p.membresia) if p.membresia.isdigit() else None
        filas.append("  (" + ", ".join([
            q(p.cedula), q(memb), q(p.nombre), q(p.apellido),
            q(p.telefono or "—"), q(p.correo or "—"),
            q(p.hora or None), q(p.observaciones or None),
        ]) + ")")
    w(",\n".join(filas) + ";")
    w("")

    w("create temp table stg_susc (")
    w("  cedula text, plan text, fecha_inicio date, fecha_fin date,")
    w("  monto_total numeric(10,2), activa boolean,")
    w("  primary key (cedula, plan, fecha_inicio)")
    w(") on commit drop;")
    w("insert into stg_susc values")
    filas = []
    for p in personas:
        ultimo = max((x.fecha_inicio for x in p.periodos), default=None)
        # Varios grupos del Excel pueden caer en el mismo período: una sola
        # suscripción (con el monto mayor) y tantos pagos como filas haya.
        vistos = {}
        for s in p.periodos:
            clave = (s.plan, s.fecha_inicio)
            prev = vistos.get(clave)
            if prev is None or s.monto_total > prev.monto_total:
                vistos[clave] = s
        for (plan, inicio), s in sorted(vistos.items(), key=lambda kv: kv[0][1]):
            filas.append("  (" + ", ".join([
                q(p.cedula), q(plan), q(inicio), q(s.fecha_fin),
                q(round(s.monto_total, 2)), q(inicio == ultimo),
            ]) + ")")
    w(",\n".join(filas) + ";")
    w("")

    w("create temp table stg_pago (")
    w("  cedula text, plan text, susc_inicio date, fecha_pago date, moneda text,")
    w("  monto numeric(14,2), metodo text, observaciones text")
    w(") on commit drop;")
    w("insert into stg_pago values")
    filas = []
    for p in personas:
        for s in p.periodos:
            if not s.moneda:
                continue
            nota = ("Migrado del Excel — pagado en bolívares"
                    if s.moneda == "VES" else "Migrado del Excel")
            filas.append("  (" + ", ".join([
                q(p.cedula), q(s.plan), q(s.fecha_inicio),
                q(s.fecha_pago or s.fecha_inicio),
                q(s.moneda), q(round(s.monto_total, 2)), q(s.metodo), q(nota),
            ]) + ")")
    w(",\n".join(filas) + ";")
    w("")

    w("""-- 1) Adelantar la secuencia por encima de las membresías del Excel, para
--    que los clientes sin número no choquen con los que sí lo traen.
perform setval('seq_membresia', greatest(
  (select coalesce(max(numero_membresia), 0) from clientes),
  (select coalesce(max(membresia), 0) from stg_cliente),
  9) + 1, false);

-- 2) Resolución de identidad. Si alguien viene sin cédula pero ya existe en la
--    base un cliente con ese mismo nombre y apellido, es la misma persona: se
--    reusa su cédula real en vez de crearle un registro placeholder duplicado.
--    Pasa cuando la hoja pierde la fila que traía la cédula. Sólo se aplica
--    cuando el emparejamiento es inequívoco (un nombre ↔ un cliente).
create temp table stg_map on commit drop as
select vieja, nueva from (
  select s.cedula as vieja, min(c.cedula) as nueva, count(*) as n
  from stg_cliente s
  join clientes c on lower(c.nombre) = lower(s.nombre)
                 and lower(c.apellido) = lower(s.apellido)
  where s.cedula like 'SIN-CED-%'
    and not exists (select 1 from stg_cliente s2 where s2.cedula = c.cedula)
  group by s.cedula
) t where n = 1;

delete from stg_map
where nueva in (select nueva from stg_map group by nueva having count(*) > 1);

update stg_cliente s set cedula = m.nueva from stg_map m where s.cedula = m.vieja;
update stg_susc    s set cedula = m.nueva from stg_map m where s.cedula = m.vieja;
update stg_pago    s set cedula = m.nueva from stg_map m where s.cedula = m.vieja;

-- 3) Clientes (idempotente por cédula). El número de membresía del Excel sólo
--    se respeta si sigue libre; si ya lo tiene otro socio se cae a la
--    secuencia, para no perder a la persona por una colisión.
insert into clientes (numero_membresia, nombre, apellido, cedula, telefono,
                      correo, bloque_id, observaciones)
select case
         when s.membresia is not null and not exists (
           select 1 from clientes c2 where c2.numero_membresia = s.membresia)
         then s.membresia
         else nextval('seq_membresia')::int
       end,
       s.nombre, s.apellido, s.cedula, s.telefono, s.correo,
       b.id, s.observaciones
from stg_cliente s
left join bloques_horarios b on b.hora = s.hora::time
on conflict (cedula) do nothing;

-- 4) Suscripciones (una por período; fecha_fin nula la calcula el trigger).
insert into suscripciones (cliente_id, plan_id, fecha_inicio, fecha_fin,
                           monto_total_usd, activa)
select c.id, pl.id, s.fecha_inicio, s.fecha_fin, s.monto_total, s.activa
from stg_susc s
join clientes c on c.cedula = s.cedula
join planes pl on pl.nombre = s.plan
where not exists (
  select 1 from suscripciones x
  where x.cliente_id = c.id and x.plan_id = pl.id
    and x.fecha_inicio = s.fecha_inicio);

-- 5) Pagos. 'Bs' = el dinero entró en bolívares; el monto es el mismo que en
--    dólares, por eso tasa_cambio = 1 (el chk_tasa exige tasa para VES).
insert into pagos (suscripcion_id, cliente_id, fecha_pago, moneda, monto,
                   tasa_cambio, monto_usd, metodo, observaciones)
select su.id, c.id, g.fecha_pago, g.moneda, g.monto,
       case when g.moneda = 'VES' then 1 else null end,
       g.monto, g.metodo, g.observaciones
from stg_pago g
join clientes c on c.cedula = g.cedula
join planes pl on pl.nombre = g.plan
join suscripciones su on su.cliente_id = c.id
                     and su.plan_id = pl.id
                     and su.fecha_inicio = g.susc_inicio
where not exists (
  select 1 from pagos x
  where x.cliente_id = c.id and x.fecha_pago = g.fecha_pago
    and x.monto_usd = g.monto and x.moneda = g.moneda);

end
$do$;

-- Resumen (las tablas de staging ya se borraron solas al cerrar la transacción).
select 'clientes' as tabla, count(*) from clientes
union all select 'suscripciones', count(*) from suscripciones
union all select 'pagos', count(*) from pagos;""")
    return "\n".join(out) + "\n"


def generar_sql_cierres(rows):
    """Hoja 'Cierres de caja' -> tabla cierres_caja (histórico, opcional)."""
    filas = []
    for r in rows:
        f = serial_to_date(r.get(0))
        if not f:
            continue
        usd = (parse_monto(r.get(1)) or 0) + (parse_monto(r.get(4)) or 0)
        ves = (parse_monto(r.get(2)) or 0) + (parse_monto(r.get(5)) or 0)
        filas.append((f, usd, ves))
    if not filas:
        return None, 0
    out = ["-- Cierres de caja históricos — generado por scripts/import_xlsx.py",
           "-- Opcional: córrelo DESPUÉS de import.sql. Las dos sentencias son",
           "-- idempotentes por separado, así que no necesitan transacción.",
           "insert into cierres_caja (fecha, total_usd, total_ves,",
           "                          total_consolidado_usd, cantidad_pagos)",
           "select v.fecha, v.usd, v.ves, v.usd + v.ves,",
           "       (select count(*) from pagos p where p.fecha_pago = v.fecha)",
           "from (values"]
    out.append(",\n".join(
        f"  ({q(f)}::date, {q(u)}::numeric, {q(b)}::numeric)" for f, u, b in filas))
    out += [") as v(fecha, usd, ves)",
            "where not exists (select 1 from cierres_caja c where c.fecha = v.fecha);",
            "",
            "-- Enlazar los pagos de esas fechas, para que cerrar_caja() no vuelva",
            "-- a cerrarlas.",
            "update pagos p set cierre_caja_id = c.id",
            "from cierres_caja c",
            "where c.fecha = p.fecha_pago and p.cierre_caja_id is null;"]
    return "\n".join(out) + "\n", len(filas)


# ── Reporte ─────────────────────────────────────────────────────────────────
def generar_sql_placeholders(personas):
    """Renombra los SIN-CED-nnn correlativos de cargas viejas al esquema estable.

    Se empareja por nombre + apellido, que es lo único que las dos versiones
    comparten. Sin esto, una recarga le asignaría a una persona la cédula
    placeholder de otra.
    """
    filas = [p for p in personas if p.cedula_placeholder]
    if not filas:
        return None
    out = [
        "-- Corrección de cédulas placeholder — scripts/import_xlsx.py",
        "-- Córrelo ANTES de import.sql, si ya hiciste una carga con el esquema",
        "-- viejo (SIN-CED-001, SIN-CED-002…).",
        "--",
        "-- Es una sola sentencia y sólo renombra cuando es seguro hacerlo:",
        "--   · el nombre corresponde a UN solo registro placeholder, y",
        "--   · la cédula destino todavía está libre.",
        "-- Si algo no cumple eso lo deja intacto y te lo muestra abajo, porque",
        "-- significa que hay dos registros de la misma persona y hay que decidir",
        "-- a mano cuál se queda.",
        "-- Re-ejecutarlo es inofensivo.",
        "",
        "update clientes c",
        "set cedula = m.nueva",
        "from (values",
    ]
    out.append(",\n".join(
        f"  ({q(p.nombre)}, {q(p.apellido)}, {q(p.cedula)})" for p in filas))
    out += [
        ") as m(nombre, apellido, nueva)",
        "where c.nombre = m.nombre",
        "  and c.apellido = m.apellido",
        "  and c.cedula like 'SIN-CED-%'",
        "  and c.cedula <> m.nueva",
        "  -- la cédula destino tiene que estar libre",
        "  and not exists (select 1 from clientes c2 where c2.cedula = m.nueva)",
        "  -- y ese nombre tiene que corresponder a un único placeholder",
        "  and 1 = (select count(*) from clientes c3",
        "           where c3.nombre = m.nombre and c3.apellido = m.apellido",
        "             and c3.cedula like 'SIN-CED-%');",
        "",
        "-- ── Diagnóstico ────────────────────────────────────────────────────",
        "-- Personas repetidas en la base (mismo nombre y apellido, dos filas).",
        "-- Lo que salga aquí hay que unificarlo a mano.",
        "select c.nombre, c.apellido, count(*) as registros,",
        "       string_agg(c.cedula, '  |  ' order by c.cedula) as cedulas,",
        "       string_agg(c.numero_membresia::text, '  |  '",
        "                  order by c.cedula) as membresias",
        "from clientes c",
        "group by c.nombre, c.apellido",
        "having count(*) > 1",
        "order by c.apellido, c.nombre;",
        "",
        "-- Placeholders que quedaron sin migrar al esquema nuevo.",
        "select cedula, nombre, apellido, numero_membresia",
        "from clientes",
        "where cedula ~ '^SIN-CED-[0-9]+$'",
        "order by apellido, nombre;",
    ]
    return "\n".join(out) + "\n"


def reporte(personas, conflictos, memb_repetidas, bloques_hoja, cierres_n, out_dir):
    n_sus = sum(len(p.periodos) for p in personas)
    pagos = [s for p in personas for s in p.periodos if s.moneda]
    deudas = [s for p in personas for s in p.periodos if not s.moneda]
    usd = sum(s.monto_total for s in pagos if s.moneda == "USD")
    ves = sum(s.monto_total for s in pagos if s.moneda == "VES")
    mens = sum(1 for s in (x for p in personas for x in p.periodos)
               if s.plan == PLAN_MENSUAL)

    print("=" * 68)
    print("  CARGA GYM OLYMPO — análisis del Excel")
    print("=" * 68)
    print(f"Clientes únicos ......... {len(personas)}"
          f"   (sin cédula: {sum(1 for p in personas if p.cedula_placeholder)})")
    print(f"Suscripciones ........... {n_sus}"
          f"   (mensuales {mens} / semanales {n_sus - mens})")
    print(f"Pagos ................... {len(pagos)}"
          f"   (USD {usd:.0f} + Bs {ves:.0f} = {usd + ves:.0f} USD)")
    print(f"Períodos sin pago ....... {len(deudas)}   (marcados 'Debe')")
    print(f"Cierres de caja ......... {cierres_n}")

    fechas = [s.fecha_inicio for p in personas for s in p.periodos]
    if fechas:
        print(f"Rango de fechas ......... {min(fechas)} → {max(fechas)}")

    print("\nBloques asignados:")
    conocidos = {"06:00", "07:00", "16:00", "17:00", "18:15"} | {
        h for h, _ in BLOQUES_NUEVOS}
    for h, n in sorted(Counter(p.hora for p in personas if p.hora).items()):
        marca = "" if h in conocidos else "   ⚠ NO EXISTE EN bloques_horarios"
        nuevo = "  (se crea)" if h in {b for b, _ in BLOQUES_NUEVOS} else ""
        print(f"  {h} -> {n}{nuevo}{marca}")
    print(f"  (sin hora) -> {sum(1 for p in personas if not p.hora)}")

    if bloques_hoja:
        raras = sorted(set(bloques_hoja) - conocidos)
        if raras:
            print(f"  horas sin mapear: {raras}")

    print("\nConflictos (misma cédula, distinto nombre) — EXCLUIDOS:")
    if not conflictos:
        print("  (ninguno)")
    for ced, gente in conflictos:
        print(f"  {ced}: {', '.join(gente)}")

    print("\nMembresías reusadas entre dos socios — se cargan por separado,")
    print("con número nuevo de la secuencia (corrígelas en la hoja):")
    if not memb_repetidas:
        print("  (ninguna)")
    for m, gente in memb_repetidas:
        print(f"  N° {m}: {', '.join(gente)}")

    print("\nFechas descartadas por imposibles (tipeo en la hoja):")
    if not ANOMALIAS_FECHA:
        print("  (ninguna)")
    for origen, columna, valor in ANOMALIAS_FECHA:
        print(f"  {origen} · {columna} = {valor}  → se usa la otra fecha del grupo")

    print(f"\nArchivos generados en {out_dir}/")
    print("Siguiente paso: pegar import.sql en el SQL Editor de Supabase.")
    print("=" * 68)


# ── Main ────────────────────────────────────────────────────────────────────
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--xlsx", default=DEFAULT_XLSX)
    ap.add_argument("--out", default=DEFAULT_OUT)
    args = ap.parse_args()

    if not os.path.exists(args.xlsx):
        sys.exit(f"No existe el archivo: {args.xlsx}")
    os.makedirs(args.out, exist_ok=True)

    hojas = read_xlsx(args.xlsx)
    for req in ("Mensuales", "Semanales"):
        if req not in hojas:
            sys.exit(f"El Excel no tiene la hoja '{req}'. Hojas: {list(hojas)}")

    crudas = leer_mensuales(hojas["Mensuales"]) + leer_semanales(hojas["Semanales"])
    bloques_hoja = [p.hora for p in crudas if p.hora]
    personas, conflictos, memb_repetidas = fusionar(crudas)

    sql = generar_sql(personas)
    with open(os.path.join(args.out, "import.sql"), "w", encoding="utf-8") as f:
        f.write(sql)

    sql_ph = generar_sql_placeholders(personas)
    if sql_ph:
        with open(os.path.join(args.out, "fix_placeholders.sql"),
                  "w", encoding="utf-8") as f:
            f.write(sql_ph)

    cierres_n = 0
    if "Cierres de caja" in hojas:
        sql_c, cierres_n = generar_sql_cierres(hojas["Cierres de caja"])
        if sql_c:
            with open(os.path.join(args.out, "import_cierres.sql"),
                      "w", encoding="utf-8") as f:
                f.write(sql_c)

    data = [
        {**{k: v for k, v in asdict(p).items() if k not in ("periodos", "_key_name")},
         "periodos": [{k: (v.isoformat() if isinstance(v, date) else v)
                       for k, v in asdict(s).items()} for s in p.periodos]}
        for p in personas
    ]
    with open(os.path.join(args.out, "import_data.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)

    reporte(personas, conflictos, memb_repetidas, bloques_hoja, cierres_n, args.out)


if __name__ == "__main__":
    main()
