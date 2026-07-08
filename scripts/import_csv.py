#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Carga masiva de clientes + suscripción activa (+ 1 pago-resumen) desde los CSV
exportados de Google Sheets hacia la base de datos de GYM OLYMPO (Supabase/Postgres).

Uso:
    # 1) Análisis SIN tocar la base (no requiere conexión):
    python3 import_csv.py

    # 2) Carga real (requiere la cadena de conexión directa de Supabase):
    export DATABASE_URL="postgresql://postgres:<PASS>@db.<ref>.supabase.co:5432/postgres"
    python3 import_csv.py --commit

Notas:
  - En modo --commit se salta RLS porque conecta como el rol 'postgres' (dueño).
  - Cada persona se inserta dentro de un SAVEPOINT: si una falla, se reporta y
    el resto continúa.
  - Idempotente por cédula: si la cédula ya existe, se omite (no duplica).
"""

import csv
import os
import re
import sys
import unicodedata
from dataclasses import dataclass, field
from datetime import date

# ── Configuración ───────────────────────────────────────────────────────────
BASE_DIR = "/home/abrahan/apps/csv"
FILE_MENSUAL = os.path.join(BASE_DIR, "Registro_Data_GYM_OLYMPO_Mensuales.csv")
FILE_SEMANAL = os.path.join(BASE_DIR, "Registro_Data_GYM_OLYMPO_Semanales.csv")

# "6:00 p. m." (18:00) no tiene bloque propio -> se mapea al bloque de noche 18:15.
HORA_6PM_A = "18:15"

# Monto por defecto de la suscripción cuando la fila no trae ningún monto.
DEFAULT_MENSUAL_USD = 20.0
DEFAULT_SEMANAL_USD = 5.0

PLAN_MENSUAL = "Mensual"
PLAN_SEMANAL = "Semanal"


# ── Utilidades de normalización ─────────────────────────────────────────────
def strip_accents(s: str) -> str:
    return "".join(
        c for c in unicodedata.normalize("NFD", s) if unicodedata.category(c) != "Mn"
    )


def norm_name(nombre: str, apellido: str) -> str:
    full = f"{nombre.strip()} {apellido.strip()}"
    full = strip_accents(full).lower()
    return re.sub(r"\s+", " ", full).strip()


def norm_cedula(raw: str) -> str:
    """Deja solo dígitos. Devuelve '' si no hay una cédula válida (>=6 dígitos)."""
    digits = re.sub(r"\D", "", raw or "")
    return digits if len(digits) >= 6 else ""


def norm_hora(raw: str) -> str:
    """'6:00 a. m.' -> '06:00'.  Devuelve '' si no se puede interpretar.

    Google Sheets exporta el meridiem con espacios no-break (U+00A0); por eso
    descartamos todo lo que no sea dígito, ':' o las letras a/p/m.
    """
    if not raw or not raw.strip():
        return ""
    s = re.sub(r"[^0-9:apm]", "", strip_accents(raw.lower()))
    m = re.match(r"(\d{1,2}):(\d{2})(am|pm)?", s)
    if not m:
        return ""
    h, mm, ampm = int(m.group(1)), int(m.group(2)), m.group(3)
    if ampm == "pm" and h != 12:
        h += 12
    if ampm == "am" and h == 12:
        h = 0
    return f"{h:02d}:{mm:02d}"


def parse_fecha(raw: str):
    """'15/6/2026' o '30/06/2026' o '17/6/26' -> date. None si no aplica."""
    if not raw or not raw.strip():
        return None
    m = re.match(r"(\d{1,2})/(\d{1,2})/(\d{2,4})", raw.strip())
    if not m:
        return None
    d, mo, y = int(m.group(1)), int(m.group(2)), int(m.group(3))
    if y < 100:
        y += 2000
    try:
        return date(y, mo, d)
    except ValueError:
        return None


def parse_monto(raw: str):
    if not raw or not raw.strip():
        return None
    txt = raw.strip().replace(",", ".")
    m = re.search(r"\d+(\.\d+)?", txt)
    return float(m.group(0)) if m else None


def infer_metodo(texto: str) -> str:
    t = strip_accents((texto or "").lower())
    if any(b in t for b in ("bnc", "bbva", "banco", "transfer", "bdv", "provincial")):
        return "transferencia"
    if "movil" in t or "pago movil" in t:
        return "pago_movil"
    return "efectivo"


# ── Modelo de fila cruda ────────────────────────────────────────────────────
@dataclass
class Row:
    origen: str          # 'mensual' | 'semanal'
    membresia: str
    nombre: str
    apellido: str
    cedula_raw: str
    telefono: str
    correo: str
    hora_raw: str
    bs: str
    usd: str
    nota: str
    fecha_inicio: object
    fecha_pago: object
    pendiente: object

    @property
    def cedula(self) -> str:
        return norm_cedula(self.cedula_raw)

    @property
    def key_name(self) -> str:
        return norm_name(self.nombre, self.apellido)

    @property
    def pagado(self):
        # El número (5/15/20) es el valor USD, esté en 'Bs' o en '$'.
        v = parse_monto(self.usd)
        if v is None:
            v = parse_monto(self.bs)
        return v

    @property
    def fecha_ref(self):
        return self.fecha_pago or self.fecha_inicio


DATE_RE = re.compile(r"^\d{1,2}/\d{1,2}/\d{2,4}$")


def is_separator(nombre: str) -> bool:
    n = (nombre or "").strip()
    return n == "" or bool(DATE_RE.match(n))


def read_mensual(path):
    rows = []
    with open(path, newline="", encoding="utf-8") as f:
        r = csv.reader(f)
        next(r, None)  # header
        for c in r:
            if len(c) < 15 or is_separator(c[2]):
                continue
            rows.append(Row(
                origen="mensual", membresia=c[1].strip(),
                nombre=c[2].strip(), apellido=c[3].strip(),
                cedula_raw=c[4], telefono=c[5].strip(), correo=c[6].strip(),
                hora_raw=c[7], bs=c[8], usd=c[9], nota=c[10].strip(),
                fecha_inicio=parse_fecha(c[11]), fecha_pago=parse_fecha(c[12]),
                pendiente=parse_monto(c[14]),
            ))
    return rows


def read_semanal(path):
    rows = []
    with open(path, newline="", encoding="utf-8") as f:
        r = csv.reader(f)
        next(r, None)  # header
        for c in r:
            if len(c) < 12 or is_separator(c[2]):
                continue
            rows.append(Row(
                origen="semanal", membresia=c[1].strip(),
                nombre=c[2].strip(), apellido=c[3].strip(),
                cedula_raw=c[4], telefono=c[5].strip(), correo=c[6].strip(),
                hora_raw=c[7], bs=c[8], usd=c[9], nota=c[10].strip(),
                fecha_inicio=parse_fecha(c[11]), fecha_pago=parse_fecha(c[11]),
                pendiente=parse_monto(c[13]),
            ))
    return rows


# ── Union-Find para deduplicar personas ─────────────────────────────────────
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


@dataclass
class Persona:
    membresia: str = ""
    nombre: str = ""
    apellido: str = ""
    cedula: str = ""          # normalizada o placeholder
    cedula_placeholder: bool = False
    telefono: str = ""
    correo: str = ""
    hora: str = ""            # '06:00' o ''
    observaciones: str = ""
    # Suscripción activa (de la fila más reciente)
    plan: str = ""
    monto_total: float = 0.0
    fecha_inicio: object = None
    pagado: float = 0.0
    metodo: str = "efectivo"
    fecha_pago: object = None
    rows: list = field(default_factory=list)


def first_nonempty(rows, attr):
    for r in rows:
        v = getattr(r, attr)
        if v and str(v).strip():
            return str(v).strip()
    return ""


def build_personas(rows):
    """Excluye conflictos (misma cédula, distinto nombre) y deduplica el resto."""
    # 1) Detectar cédulas con más de un nombre distinto -> conflicto.
    ced_names = {}
    for r in rows:
        if r.cedula:
            ced_names.setdefault(r.cedula, set()).add(r.key_name)
    conflict_ceds = {c for c, names in ced_names.items() if len(names) > 1}

    conflictos = []
    for c in sorted(conflict_ceds):
        involucrados = sorted({
            f"{r.nombre} {r.apellido} (memb {r.membresia or '—'}, {r.origen})"
            for r in rows if r.cedula == c
        })
        conflictos.append((c, involucrados))

    usable = [r for r in rows if r.cedula not in conflict_ceds]

    # 2) Union-find por cédula / membresía / nombre.
    uf = UF(len(usable))
    by_ced, by_memb, by_name = {}, {}, {}
    for i, r in enumerate(usable):
        if r.cedula:
            by_ced.setdefault(r.cedula, []).append(i)
        if r.membresia:
            by_memb.setdefault(r.membresia, []).append(i)
        by_name.setdefault(r.key_name, []).append(i)
    for group in list(by_ced.values()) + list(by_memb.values()) + list(by_name.values()):
        for j in group[1:]:
            uf.union(group[0], j)

    comps = {}
    for i in range(len(usable)):
        comps.setdefault(uf.find(i), []).append(usable[i])

    personas = []
    for comp_rows in comps.values():
        comp_rows.sort(key=lambda r: r.fecha_ref or date.min)
        latest = comp_rows[-1]
        p = Persona(rows=comp_rows)
        p.nombre = first_nonempty(comp_rows, "nombre")
        p.apellido = first_nonempty(comp_rows, "apellido")
        p.membresia = first_nonempty(reversed(comp_rows), "membresia")
        p.telefono = first_nonempty(comp_rows, "telefono")
        p.correo = first_nonempty(comp_rows, "correo")
        p.observaciones = latest.nota

        ced = first_nonempty(comp_rows, "cedula")
        if ced:
            p.cedula = ced
        else:
            p.cedula = f"SIN-CED-{p.membresia or p.nombre[:4].upper()}"
            p.cedula_placeholder = True

        # Hora -> bloque (primera no vacía).
        for r in comp_rows:
            h = norm_hora(r.hora_raw)
            if h:
                p.hora = HORA_6PM_A if h == "18:00" else h
                break

        # Suscripción activa = fila más reciente.
        p.plan = PLAN_MENSUAL if latest.origen == "mensual" else PLAN_SEMANAL
        p.fecha_inicio = latest.fecha_inicio or latest.fecha_pago
        p.fecha_pago = latest.fecha_pago
        pagado = latest.pagado or 0.0
        pend = latest.pendiente or 0.0
        default = DEFAULT_MENSUAL_USD if latest.origen == "mensual" else DEFAULT_SEMANAL_USD
        p.pagado = pagado
        p.monto_total = (pagado + pend) if (pagado + pend) > 0 else default
        p.metodo = infer_metodo(latest.nota)
        personas.append(p)

    personas.sort(key=lambda x: (x.apellido, x.nombre))
    return personas, conflictos


# ── Reporte (dry-run / parse-only) ──────────────────────────────────────────
def print_report(personas, conflictos, bloque_map=None):
    print("=" * 72)
    print("  ANÁLISIS DE CARGA — GYM OLYMPO")
    print("=" * 72)

    print(f"\nPersonas únicas a cargar: {len(personas)}")
    mens = sum(1 for p in personas if p.plan == PLAN_MENSUAL)
    sem = len(personas) - mens
    print(f"  · Suscripción Mensual: {mens}")
    print(f"  · Suscripción Semanal: {sem}")

    con_pago = [p for p in personas if p.pagado > 0]
    print(f"  · Con pago-resumen (>0): {len(con_pago)}  "
          f"(suma pagada ≈ {sum(p.pagado for p in con_pago):.2f} USD)")

    sin_ced = [p for p in personas if p.cedula_placeholder]
    sin_cor = [p for p in personas if not p.correo]
    sin_tel = [p for p in personas if not p.telefono]
    print(f"  · Sin cédula (placeholder): {len(sin_ced)}")
    print(f"  · Sin correo: {len(sin_cor)}")
    print(f"  · Sin teléfono: {len(sin_tel)}")

    # Horas sin bloque conocido.
    horas = {}
    for p in personas:
        if p.hora:
            horas[p.hora] = horas.get(p.hora, 0) + 1
    print("\nDistribución de bloque asignado:")
    for h in sorted(horas):
        estado = ""
        if bloque_map is not None and h not in bloque_map:
            estado = "  ⚠ SIN BLOQUE EN LA BASE"
        print(f"  {h} -> {horas[h]} persona(s){estado}")
    sin_bloque = sum(1 for p in personas if not p.hora)
    print(f"  (sin hora) -> {sin_bloque} persona(s) quedan sin bloque")

    print("\n" + "-" * 72)
    print("  ⛔ EXCLUIDOS: misma cédula, distinto nombre (agrégalos manual)")
    print("-" * 72)
    if not conflictos:
        print("  (ninguno)")
    for ced, gente in conflictos:
        print(f"\n  Cédula {ced}:")
        for g in gente:
            print(f"    - {g}")

    if sin_ced:
        print("\n" + "-" * 72)
        print("  Personas SIN cédula (se les puso placeholder 'SIN-CED-…'):")
        print("-" * 72)
        for p in sin_ced:
            print(f"    - {p.nombre} {p.apellido} (memb {p.membresia or '—'}) -> {p.cedula}")
    print("\n" + "=" * 72)


# ── Carga real ──────────────────────────────────────────────────────────────
def commit(personas):
    try:
        import psycopg2
    except ImportError:
        sys.exit("Falta psycopg2. Instala:  pip install psycopg2-binary")

    dsn = os.environ.get("DATABASE_URL")
    if not dsn:
        sys.exit("Define DATABASE_URL con la cadena de conexión directa de Supabase.")

    conn = psycopg2.connect(dsn)
    conn.autocommit = False
    cur = conn.cursor()

    # Catálogos
    cur.execute("select nombre, id from planes")
    plan_ids = {n: i for n, i in cur.fetchall()}
    for needed in (PLAN_MENSUAL, PLAN_SEMANAL):
        if needed not in plan_ids:
            sys.exit(f"No existe el plan '{needed}' en la tabla planes.")

    cur.execute("select to_char(hora,'HH24:MI'), id from bloques_horarios")
    bloque_map = {h: i for h, i in cur.fetchall()}

    creados, omitidos, fallidos = 0, 0, 0
    for p in personas:
        cur.execute("SAVEPOINT sp")
        try:
            bloque_id = bloque_map.get(p.hora) if p.hora else None
            memb = int(p.membresia) if p.membresia.isdigit() else None

            cols = ["nombre", "apellido", "cedula", "telefono", "correo",
                    "bloque_id", "observaciones"]
            vals = [p.nombre, p.apellido, p.cedula, p.telefono, p.correo,
                    bloque_id, p.observaciones or None]
            if memb is not None:
                cols.insert(0, "numero_membresia")
                vals.insert(0, memb)
            ph = ",".join(["%s"] * len(vals))
            cur.execute(
                f"insert into clientes ({','.join(cols)}) values ({ph}) "
                f"on conflict (cedula) do nothing returning id", vals)
            got = cur.fetchone()
            if not got:
                omitidos += 1
                cur.execute("RELEASE SAVEPOINT sp")
                continue
            cliente_id = got[0]

            cur.execute(
                "insert into suscripciones (cliente_id, plan_id, fecha_inicio, "
                "monto_total_usd) values (%s,%s,%s,%s) returning id",
                (cliente_id, plan_ids[p.plan],
                 p.fecha_inicio or date.today(), round(p.monto_total, 2)))
            susc_id = cur.fetchone()[0]

            if p.pagado > 0:
                cur.execute(
                    "insert into pagos (suscripcion_id, cliente_id, fecha_pago, "
                    "moneda, monto, monto_usd, metodo, observaciones) "
                    "values (%s,%s,%s,'USD',%s,%s,%s,%s)",
                    (susc_id, cliente_id, p.fecha_pago or date.today(),
                     round(p.pagado, 2), round(p.pagado, 2), p.metodo,
                     "Pago-resumen migrado desde CSV"))

            creados += 1
            cur.execute("RELEASE SAVEPOINT sp")
        except Exception as e:  # noqa: BLE001
            fallidos += 1
            cur.execute("ROLLBACK TO SAVEPOINT sp")
            print(f"  ⚠ Falló {p.nombre} {p.apellido} (ced {p.cedula}): {e}")

    # Reajustar la secuencia de membresía.
    cur.execute("select coalesce(max(numero_membresia),0) from clientes")
    maxm = cur.fetchone()[0]
    cur.execute("select setval('seq_membresia', %s)", (maxm + 1,))

    conn.commit()
    cur.close()
    conn.close()
    print(f"\n✅ Creados: {creados} | Omitidos (cédula ya existía): {omitidos} "
          f"| Fallidos: {fallidos}")
    print(f"   Secuencia de membresía ajustada a {maxm + 1}.")


# ── Main ────────────────────────────────────────────────────────────────────
def main():
    rows = read_mensual(FILE_MENSUAL) + read_semanal(FILE_SEMANAL)
    personas, conflictos = build_personas(rows)

    if "--commit" in sys.argv:
        # Carga real: el reporte de bloques usa el mapa real de la base.
        commit(personas)
    else:
        print_report(personas, conflictos, bloque_map=None)
        print("\nEsto fue SOLO análisis. Para cargar de verdad:")
        print('  export DATABASE_URL="postgresql://postgres:<PASS>@db.<ref>'
              '.supabase.co:5432/postgres"')
        print("  python3 import_csv.py --commit")


if __name__ == "__main__":
    main()
