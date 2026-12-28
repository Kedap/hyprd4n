#!/usr/bin/env python3
"""La próxima reunión, para la isla. Lee la copia sin conexión de Thunderbird y no la modifica.
Uso: proxima.py                 JSON [{titulo, inicio, fin, enlace}]: en curso o en las próximas 12 h.
                                Son varias solo si coinciden
     proxima.py abrir ENLACE    abre esa videollamada, si es de una de ellas
     proxima.py revisar         dice si falta la copia; en Thunderbird: propiedades del calendario → Soporte sin conexión
"""
import datetime as dt
import json
import os
import pathlib
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
from urllib.parse import urlsplit
from zoneinfo import ZoneInfo

UTC = dt.timezone.utc
TODO_EL_DIA, SE_REPITE = 8, 16  # CAL_ITEM_FLAG, en calStorageHelpers.sys.mjs
VENTANA = dt.timedelta(hours=12)
COINCIDEN = dt.timedelta(minutes=10)
# Cualquiera puede mandarte una invitación: solo se abren videollamadas conocidas
VIDEO = re.compile(r"(meet\.google\.com|([\w-]+\.)*zoom\.us|teams\.(microsoft|live)\.com|([\w-]+\.)*webex\.com|meet\.jit\.si|whereby\.com)")
DONDE = ["X-GOOGLE-CONFERENCE", "X-MICROSOFT-SKYPETEAMSMEETINGURL", "URL", "LOCATION", "DESCRIPTION"]


def buscar_base():
    casa = pathlib.Path.home()
    bases = [b for raiz in (casa / ".config/thunderbird", casa / ".thunderbird") for b in raiz.glob("*/calendar-data/cache.sqlite")]
    return max(bases, key=lambda b: b.stat().st_mtime, default=None)


def zona(texto):
    if not texto or texto == "floating":
        return None  # hora local
    dentro = re.search(r"^TZID:(.+?)\s*$", texto, re.M)
    try:
        return ZoneInfo((dentro[1] if dentro else texto).strip())
    except (KeyError, ValueError, OSError):
        return None


def cuando(micros, tz):
    """El instante guardado. Las horas flotantes se guardan como si fueran UTC."""
    f = dt.datetime.fromtimestamp(micros / 1e6, UTC)
    return f.replace(tzinfo=None).astimezone() if tz == "floating" else f


def fechas(linea, z):
    """Los valores de EXDATE o RDATE: instantes, o días enteros."""
    for v in linea.rpartition(":")[2].split(","):
        if m := re.match(r"(\d{8})(?:T(\d{6})(Z?))?", v.strip()):
            if not m[2]:
                yield dt.datetime.strptime(m[1], "%Y%m%d").date()
            else:
                f = dt.datetime.strptime(m[1] + m[2], "%Y%m%d%H%M%S")
                yield f.replace(tzinfo=UTC) if m[3] else f.replace(tzinfo=z).astimezone(UTC)


def repeticiones(inicio, z, lineas, desde, hasta):
    """Inicios entre desde y hasta. Se cuentan con la hora de pared de la reunión: a las 10 sigue siendo a las 10 al cambiar el horario."""
    from dateutil.rrule import rrulestr
    pared = lambda f: f.astimezone(z).replace(tzinfo=None)
    lineas = [l.replace("\r\n ", "").strip() for l in lineas]
    fuera = {f for l in lineas if l.startswith("EXDATE") for f in fechas(l, z)}
    salen = {inicio, *(f for l in lineas if l.startswith("RDATE") for f in fechas(l, z) if isinstance(f, dt.datetime))}
    for l in lineas:
        if l.startswith("RRULE:"):
            hasta_utc = lambda m: "UNTIL=" + pared(dt.datetime.strptime(m[1], "%Y%m%dT%H%M%S").replace(tzinfo=UTC)).strftime("%Y%m%dT%H%M%S")
            regla = rrulestr(re.sub(r"UNTIL=(\d{8}T\d{6})Z", hasta_utc, l), dtstart=pared(inicio))
            for f in regla.xafter(pared(desde), inc=True):
                if f > pared(hasta):
                    break
                salen.add(f.replace(tzinfo=z).astimezone(UTC))
    return [f for f in salen if desde <= f <= hasta and f not in fuera and pared(f).date() not in fuera]


def enlace(valores):
    for clave in DONDE:
        for url in re.findall(r"https://[^\s\"'<>\\]+", valores.get(clave, "")):
            try:
                partes = urlsplit(url)
                if VIDEO.fullmatch(partes.netloc.lower()):  # netloc: ni usuario ni puerto
                    return url.rstrip(".,;)")
            except ValueError:
                pass
    return ""


def leer(c, ahora):
    texto = lambda v: v.decode("utf-8", "replace") if isinstance(v, bytes) else str(v or "")
    reglas, propias, cambiadas = {}, {}, set()
    for cal, id, linea in c.execute("SELECT cal_id, item_id, icalString FROM cal_recurrence"):
        reglas.setdefault((cal, id), []).append(texto(linea))
    filas = c.execute("""SELECT cal_id, id, title, ical_status, flags, event_start, event_end, event_start_tz, recurrence_id
                         FROM cal_events WHERE coalesce(offline_journal, 0) != 4""").fetchall()
    cambiadas = {(f[0], f[1], f[8]) for f in filas if f[8] is not None}
    for cal, id, titulo, estado, flags, ini, fin, tz, original in filas:
        flags = flags or 0
        if ini is None or fin is None or flags & TODO_EL_DIA or (estado == "CANCELLED"):
            continue
        inicio, dura = cuando(ini, tz), dt.timedelta(microseconds=fin - ini)
        if dura >= VENTANA:
            continue
        salen = [inicio]
        if flags & SE_REPITE and original is None:
            try:
                salen = repeticiones(inicio, zona(tz), reglas.get((cal, id), []), ahora - dura, ahora + VENTANA)
            except (ValueError, TypeError, OverflowError):
                continue
            salen = [f for f in salen if (cal, id, round(f.timestamp() * 1e6)) not in cambiadas]
        for f in salen:
            if f + dura > ahora and f <= ahora + VENTANA:
                yield f, f + dura, texto(titulo), (cal, id, original)


def proximas(ruta, ahora):
    # Thunderbird tiene la base bloqueada mientras está abierto: se lee una copia, en una carpeta solo tuya
    with tempfile.TemporaryDirectory(prefix="hypr-agenda-", dir=os.environ.get("XDG_RUNTIME_DIR")) as d:
        copia = pathlib.Path(d) / "cache.sqlite"
        shutil.copyfile(ruta, copia)
        wal = pathlib.Path(f"{ruta}-wal")
        if wal.exists():
            shutil.copyfile(wal, f"{copia}-wal")
        c = sqlite3.connect(copia)
        try:
            todas = sorted(leer(c, ahora), key=lambda r: r[0])
            pronto = [r for r in todas if ahora < r[0] <= ahora + dt.timedelta(minutes=10)]
            en_curso = [r for r in todas if r[0] <= ahora]
            elegida = (pronto or en_curso[-1:] or todas or [None])[0]
            if not elegida:
                return []
            salen = {}
            for inicio, fin, titulo, (cal, id, original) in todas:
                if abs(inicio - elegida[0]) >= COINCIDEN:
                    continue
                valores = {k: v.decode("utf-8", "replace") if isinstance(v, bytes) else str(v or "") for k, v in c.execute(
                    "SELECT key, value FROM cal_properties WHERE cal_id = ? AND item_id = ? AND recurrence_id IS ?", (cal, id, original))}
                r = {"titulo": " ".join(titulo.split()) or "Reunión", "inicio": int(inicio.timestamp()), "fin": int(fin.timestamp()), "enlace": enlace(valores)}
                # La misma invitación puede estar en dos de tus cuentas
                salen.setdefault((r["inicio"], r["titulo"], r["enlace"]), r)
            return list(salen.values())
        finally:
            c.close()


def proxima(ruta, ahora):
    return next(iter(proximas(ruta, ahora)), None)


def main():
    orden, ruta = (sys.argv[1:] or [""])[0], buscar_base()
    if orden == "revisar":
        if ruta is None:
            print("Thunderbird no guarda copia del calendario: propiedades del calendario → Soporte sin conexión")
        return ruta is None
    try:
        todas = proximas(ruta, dt.datetime.now(UTC)) if ruta else []
    except (sqlite3.Error, OSError, ImportError):  # otra versión, a medio escribir o sin dateutil
        todas = []
    if orden == "abrir":
        url = sys.argv[2] if len(sys.argv) > 2 else ""
        if not url or url not in [r["enlace"] for r in todas]:
            return 1
        subprocess.Popen(["xdg-open", url], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return 0
    print(json.dumps(todas, ensure_ascii=False))


if __name__ == "__main__":
    sys.exit(main())
