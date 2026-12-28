#!/usr/bin/env python3
"""Pruebas de la próxima reunión, con una base como la de Thunderbird e invitaciones inventadas."""
import datetime as dt
import importlib.util
import json
import os
import pathlib
import sqlite3
import subprocess
import sys
import tempfile
from zoneinfo import ZoneInfo

RUTA = pathlib.Path(__file__).resolve().parent.parent / "shell/bin/proxima.py"
spec = importlib.util.spec_from_file_location("proxima", RUTA)
p = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(p)

MX, UTC = ZoneInfo("America/Mexico_City"), dt.timezone.utc
AHORA = dt.datetime(2027, 1, 13, 10, 0, tzinfo=MX)  # miércoles
micro = lambda f: int(f.timestamp() * 1_000_000)
fallos = 0


def base(carpeta):
    c = sqlite3.connect(pathlib.Path(carpeta) / "cache.sqlite")
    c.executescript("""
        CREATE TABLE cal_events (cal_id TEXT, id TEXT, title TEXT, ical_status TEXT, flags INTEGER, event_start INTEGER, event_end INTEGER,
            event_start_tz TEXT, event_end_tz TEXT, recurrence_id INTEGER, recurrence_id_tz TEXT, offline_journal INTEGER);
        CREATE TABLE cal_recurrence (item_id TEXT, cal_id TEXT, icalString TEXT);
        CREATE TABLE cal_properties (item_id TEXT, key TEXT, value BLOB, recurrence_id INTEGER, recurrence_id_tz TEXT, cal_id TEXT);""")
    return c


def evento(c, id, inicio, minutos=60, titulo=None, estado=None, flags=0, tz="America/Mexico_City", original=None, reglas=(), props={}, borrado=None):
    c.execute("INSERT INTO cal_events VALUES ('c',?,?,?,?,?,?,?,?,?,?,?)", (id, titulo or id, estado, flags | (16 if reglas else 0), micro(inicio),
              micro(inicio + dt.timedelta(minutes=minutos)), tz, tz, original and micro(original), original and tz, borrado))
    c.executemany("INSERT INTO cal_recurrence VALUES (?,'c',?)", [(id, r) for r in reglas])
    c.executemany("INSERT INTO cal_properties VALUES (?,?,?,?,?,'c')", [(id, k, v, original and micro(original), original and tz) for k, v in props.items()])


def caso(nombre, esperado, *eventos, ahora=AHORA):
    global fallos
    with tempfile.TemporaryDirectory() as d:
        c = base(d)
        for e in eventos:
            e(c)
        c.commit(); c.close()
        r = p.proxima(pathlib.Path(d) / "cache.sqlite", ahora)
    obtenido = r and f"{r['titulo']} {dt.datetime.fromtimestamp(r['inicio'], MX):%d %H:%M}"
    print(("ok    " if obtenido == esperado else "FAIL  ") + nombre + ("" if obtenido == esperado else f"\n      esperado: {esperado}\n      obtenido: {obtenido}"))
    fallos += obtenido != esperado
    return r


E = lambda *a, **k: lambda c: evento(c, *a, **k)
a_las = lambda h, m=0, dia=13, mes=1: dt.datetime(2027, mes, dia, h, m, tzinfo=MX)

caso("nada", None)
caso("la_primera", "junta 13 11:00", E("tarde", a_las(16)), E("junta", a_las(11)))
caso("ya_paso", None, E("vieja", a_las(8)))
caso("en_curso", "ahora 13 09:30", E("ahora", a_las(9, 30)), E("luego", a_las(12)))
caso("la_que_empieza_ya_gana_a_la_que_acaba", "sigue 13 10:05", E("ahora", a_las(9, 30)), E("sigue", a_las(10, 5)))
caso("muy_lejos", None, E("mañana", a_las(11, dia=14)))
caso("todo_el_dia", None, E("feriado", a_las(0), minutos=1440, flags=8))
caso("cancelada", None, E("no", a_las(11), estado="CANCELLED"))
caso("borrada_sin_sincronizar", None, E("no", a_las(11), borrado=4))
caso("otra_zona", "madrid 13 11:00", E("madrid", dt.datetime(2027, 1, 13, 18, tzinfo=ZoneInfo("Europe/Madrid")), tz="Europe/Madrid"))
caso("zona_desconocida", "x 13 11:00", E("x", a_las(11), tz="BEGIN:VTIMEZONE\r\nTZID:Rara\r\nEND:VTIMEZONE"))

SEMANAL = "RRULE:FREQ=WEEKLY;BYDAY=WE"
caso("se_repite", "semanal 13 11:00", E("semanal", a_las(11, dia=6), reglas=[SEMANAL]))
caso("hasta_en_utc", "semanal 13 11:00", E("semanal", a_las(11, dia=6), reglas=[SEMANAL + ";UNTIL=20270113T170000Z"]))
caso("ya_termino_de_repetirse", None, E("semanal", a_las(11, dia=6), reglas=[SEMANAL + ";UNTIL=20270112T235959Z"]))
caso("hoy_no_hay", None, E("semanal", a_las(11, dia=6), reglas=[SEMANAL, "EXDATE;TZID=America/Mexico_City:20270113T110000"]))
caso("hoy_no_hay_utc", None, E("semanal", a_las(11, dia=6), reglas=[SEMANAL, "EXDATE:20270113T170000Z"]))
caso("movida", "semanal 13 15:00", E("semanal", a_las(11, dia=6), reglas=[SEMANAL]), E("semanal", a_las(15), original=a_las(11)))
caso("cancelada_solo_hoy", None, E("semanal", a_las(11, dia=6), reglas=[SEMANAL]), E("semanal", a_las(11), original=a_las(11), estado="CANCELLED"))
caso("cambio_de_horario", "ny 15 08:00", E("ny", dt.datetime(2027, 3, 1, 10, tzinfo=ZoneInfo("America/New_York")), tz="America/New_York",
     reglas=["RRULE:FREQ=WEEKLY;BYDAY=MO"]), ahora=dt.datetime(2027, 3, 15, 7, tzinfo=MX))  # EE. UU. adelanta el 14; México ya no
caso("regla_rota_no_tapa_las_demas", "buena 13 12:00", E("mala", a_las(11, dia=6), reglas=["RRULE:FREQ=NADA"]), E("buena", a_las(12)))
caso("muchos_anos", "diaria 13 11:00", E("diaria", dt.datetime(2009, 1, 1, 11, tzinfo=MX), reglas=["RRULE:FREQ=DAILY"]))


def enlace(nombre, esperado, **props):
    global fallos
    r = caso("enlace_" + nombre, "j 13 11:00", E("j", a_las(11), props={k.replace("_", "-"): v for k, v in props.items()}))
    bien = r and r["enlace"] == esperado
    if not bien:
        print(f"FAIL  enlace_{nombre}: {r and r['enlace']}")
    fallos += not bien


enlace("meet", "https://meet.google.com/abc-defg-hij", X_GOOGLE_CONFERENCE="https://meet.google.com/abc-defg-hij")
enlace("en_la_descripcion", "https://us02web.zoom.us/j/123?pwd=x", DESCRIPTION='Únete: <a href="https://us02web.zoom.us/j/123?pwd=x">aquí</a>')
enlace("binario", "https://meet.google.com/abc", LOCATION=b"https://meet.google.com/abc")
for i, malo in enumerate(["http://meet.google.com/abc", "https://meet.google.com.malo.mx/abc", "https://x@meet.google.com:80/abc", "https://malo.mx/?u=https://meet.google.com/abc",
                          "file:///etc/passwd", "https://malozoom.us/j/1"]):
    enlace(f"dudoso_{i}", "", LOCATION=malo)

def varias(nombre, esperado, *eventos):
    global fallos
    with tempfile.TemporaryDirectory() as d:
        c = base(d)
        for e in eventos:
            e(c)
        c.commit(); c.close()
        obtenido = [r["titulo"] for r in p.proximas(pathlib.Path(d) / "cache.sqlite", AHORA)]
    print(f"ok    {nombre}" if obtenido == esperado else f"FAIL  {nombre}: {obtenido}")
    fallos += obtenido != esperado


ZOOM, MEET = {"LOCATION": "https://zoom.us/j/1"}, {"LOCATION": "https://meet.google.com/abc"}
varias("ninguna", [])
varias("dos_a_la_misma_hora", ["a", "b"], E("a", a_las(11)), E("b", a_las(11)), E("tarde", a_las(13)))
varias("casi_a_la_misma_hora", ["a", "b"], E("a", a_las(11)), E("b", a_las(11, 5)), E("c", a_las(11, 30)))
varias("dos_en_curso", ["a", "b"], E("a", a_las(9, 30)), E("b", a_las(9, 30)), E("tarde", a_las(13)))
varias("la_misma_en_dos_cuentas", ["Junta"], E("x1", a_las(11), titulo="Junta", props=MEET), E("x2", a_las(11), titulo="Junta", props=MEET))
varias("mismo_nombre_otro_enlace", ["Junta", "Junta"], E("x1", a_las(11), titulo="Junta", props=MEET), E("x2", a_las(11), titulo="Junta", props=ZOOM))

# Sin copia, rota o de otra versión: null y sin errores
with tempfile.TemporaryDirectory() as d:
    perfil = pathlib.Path(d) / ".config/thunderbird/x.default/calendar-data"
    perfil.mkdir(parents=True)
    correr = lambda *a: subprocess.run(["/usr/bin/python3", RUTA, *a], capture_output=True, text=True,
                                       env={"HOME": d, "PATH": os.environ["PATH"], "XDG_RUNTIME_DIR": d})
    resultados = [(correr().stdout.strip(), correr().stderr, correr("revisar").returncode)]
    (perfil / "cache.sqlite").write_bytes(b"no soy una base" * 100)
    resultados.append((correr().stdout.strip(), correr().stderr))
    (perfil / "cache.sqlite").unlink()
    sqlite3.connect(perfil / "cache.sqlite").execute("CREATE TABLE otra (x)")
    resultados.append((correr().stdout.strip(), correr().stderr))
    (perfil / "cache.sqlite").unlink()
    c = base(perfil); evento(c, "abierta", dt.datetime.now(UTC) + dt.timedelta(minutes=5)); c.commit()
    c.execute("PRAGMA locking_mode=EXCLUSIVE"); c.execute("BEGIN EXCLUSIVE")  # como con Thunderbird abierto
    resultados.append([r["titulo"] for r in json.loads(correr().stdout or "[]")])
    resultados.append(correr("abrir", "https://meet.google.com/no-es-tuya").returncode)  # solo enlaces de tu agenda
    resultados.append((correr("revisar").returncode, [x.name for x in pathlib.Path(d).iterdir() if x.name != ".config"]))
    esperado = [("[]", "", 1), ("[]", ""), ("[]", ""), ["abierta"], 1, (0, [])]
    print("ok    sin_base_util" if resultados == esperado else f"FAIL  sin_base_util: {resultados}")
    fallos += resultados != esperado
sys.exit(bool(fallos))
