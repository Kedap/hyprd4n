#!/usr/bin/env python3
"""Calcula los pesos de bin/oido.py (shell/oido/pesos.json). Solo hace falta para cambiarlos: pide numpy y ffmpeg.

  entrenar.py CARPETA   baja a CARPETA unas 750 muestras públicas de 30 s, de listas de Deezer por género
                        (si ya están, las usa), mide el acierto con artistas que no ha oído y guarda los pesos
"""
import concurrent.futures as cf
import json
import multiprocessing
import os
import pathlib
import subprocess
import sys
import time
import urllib.parse
import urllib.request

os.environ.setdefault("OPENBLAS_NUM_THREADS", "2")
import numpy as np  # noqa: E402

AQUI = pathlib.Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(AQUI.parent / "bin"))
import oido  # noqa: E402

LISTAS = {
    "tumbado": ["corridos tumbados", "corridos tumbados 2024"], "banda": ["banda sinaloense", "banda romantica"],
    "norteno": ["norteñas", "corridos norteños clasicos"], "ranchera": ["rancheras mariachi", "rancheras clasicas"],
    "cumbia": ["cumbia mexicana", "cumbias sonideras"], "urbano": ["reggaeton", "reggaeton hits"],
    "rap": ["rap en español", "hip hop"], "bolero": ["boleros", "trios boleros"], "rock": ["rock en español", "rock classics"],
    "electronica": ["techno house", "edm"], "pop": ["pop hits", "pop en español"], "lofi": ["lofi beats", "lofi hip hop"],
    "calma": ["piano relax", "jazz suave"]}
MEL = np.zeros((oido.MELES, oido.VENTANA // 2 + 1))
for i, filtro in enumerate(oido.FILTROS):
    for k, peso in filtro:
        MEL[i, k] = peso
COSENOS = np.array(oido.COSENOS)


def pedir(url, **datos):
    for _ in range(3):
        try:
            r = json.load(urllib.request.urlopen(url + ("?" + urllib.parse.urlencode(datos) if datos else ""), timeout=15))
            if "error" not in r:
                return r
        except (OSError, ValueError):
            pass
        time.sleep(2)
    return {}


def juntar(carpeta):
    """Hasta 60 canciones por género y 2 por artista: [género, id, artista, título]."""
    vistas, lista = set(), []
    for genero, busquedas in LISTAS.items():
        van, por_artista = 0, {}
        for lista_id in [p["id"] for b in busquedas for p in pedir("https://api.deezer.com/search/playlist", q=b, limit=6).get("data", [])]:
            for t in pedir(f"https://api.deezer.com/playlist/{lista_id}/tracks", limit=100).get("data", []) if van < 60 else []:
                artista = t["artist"]["name"]
                if not t.get("preview") or t["id"] in vistas or por_artista.get(artista, 0) > 1 or van >= 60:
                    continue
                vistas.add(t["id"])
                try:
                    (carpeta / "mp3" / f"{t['id']}.mp3").write_bytes(urllib.request.urlopen(t["preview"], timeout=20).read())
                except OSError:
                    continue
                van, por_artista[artista] = van + 1, por_artista.get(artista, 0) + 1
                lista.append([genero, t["id"], artista, t["title"]])
        print(genero, van, flush=True)
    return lista


def rasgos(x):
    """Lo mismo que oido.rasgos, pero rápido."""
    x = x / (np.sqrt((x ** 2).mean()) + 1e-9) * 0.1
    ventanas = np.lib.stride_tricks.sliding_window_view(x, oido.VENTANA)[::oido.SALTO] * np.array(oido.HANN)
    m = np.log(np.abs(np.fft.rfft(ventanas, axis=1)) ** 2 @ MEL.T + 1e-4)
    t, sube = m @ COSENOS.T, np.maximum(0, np.diff(m, axis=0))
    r = [t.mean(0), t.std(0), np.diff(t, axis=0).std(0), m.mean(0) - m.mean(), m.std(0), sube.mean(0)]
    for a, b in ((0, 8), (8, 24), (24, oido.MELES)):
        g = sube[:, a:b].mean(1)
        i, suma = np.arange(len(g)), np.r_[0, np.cumsum(g)]
        desde, hasta = np.maximum(0, i - 21), np.minimum(len(g), i + 22)
        g = g - (suma[hasta] - suma[desde]) / (hasta - desde)
        cada = [round(oido.TASA / oido.SALTO * 60 / (50 * 8 ** (i / 23))) for i in range(24)]
        r.append([(g[c:] * g[:-c]).sum() / ((g * g).sum() + 1e-9) for c in cada])
    return np.concatenate([np.ravel(v) for v in r])


def medir(ruta):
    """El principio y el final de la muestra, 15 segundos cada uno."""
    s = subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-i", ruta, "-ac", "1", "-ar", str(oido.TASA), "-f", "f32le", "-"],
                       capture_output=True).stdout
    x, n = np.frombuffer(s[:len(s) // 4 * 4], np.float32), oido.TROZO * oido.TASA
    return [rasgos(x[:n]), rasgos(x[-n:])] if len(x) > 1.6 * n else None


def ajustar(x, y, clases, vueltas=300, freno=0.03):
    """Regresión logística (Adam), con cada género pesando igual."""
    media, desvio = x.mean(0), x.std(0) + 1e-6
    a, cierto = np.c_[(x - media) / desvio, np.ones(len(x))], np.eye(clases)[y]
    peso = 1 / np.bincount(y, minlength=clases)[y]
    peso, w = peso / peso.sum(), np.zeros((a.shape[1], clases))
    v, s = w.copy(), w.copy()
    for t in range(1, vueltas + 1):
        g = a.T @ ((suave(a @ w) - cierto) * peso[:, None]) + freno * np.r_[w[:-1], 0 * w[-1:]]
        v, s = 0.9 * v + 0.1 * g, 0.999 * s + 0.001 * g * g
        w -= 0.02 * (v / (1 - 0.9 ** t)) / (np.sqrt(s / (1 - 0.999 ** t)) + 1e-8)
    return media, desvio, w


def suave(p):
    e = np.exp(p - p.max(1, keepdims=True))
    return e / e.sum(1, keepdims=True)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    carpeta = pathlib.Path(sys.argv[1])
    (carpeta / "mp3").mkdir(parents=True, exist_ok=True)
    if not (carpeta / "lista.json").exists():
        (carpeta / "lista.json").write_text(json.dumps(juntar(carpeta), ensure_ascii=False))
    lista = json.loads((carpeta / "lista.json").read_text())
    with cf.ProcessPoolExecutor(4, mp_context=multiprocessing.get_context("fork")) as varios:
        medidas = list(varios.map(medir, [carpeta / "mp3" / f"{t[1]}.mp3" for t in lista], chunksize=8))
    lista, medidas = zip(*[(t, m) for t, m in zip(lista, medidas) if m])
    generos = sorted({t[0] for t in lista})
    x, y = np.concatenate(medidas), np.repeat([generos.index(t[0]) for t in lista], 2)
    artistas = sorted({t[2] for t in lista})
    np.random.default_rng(1).shuffle(artistas)
    grupo = {a: i % 5 for i, a in enumerate(artistas)}
    grupo = np.repeat([grupo[t[2]] for t in lista], 2)

    def probar(k):
        media, desvio, w = ajustar(x[grupo != k], y[grupo != k], len(generos))
        return suave(np.c_[(x[grupo == k] - media) / desvio, np.ones((grupo == k).sum())] @ w)
    p = np.zeros((len(x), len(generos)))
    with cf.ThreadPoolExecutor(2) as varios:
        for k, parte in enumerate(varios.map(probar, range(5))):
            p[grupo == k] = parte
    p, cierto = (p[::2] + p[1::2]) / 2, y[::2]
    print(f"{len(lista)} canciones; género: {100 * (p.argmax(1) == cierto).mean():.0f} %")
    for duda in ("", "tumbado"):
        casos = [(oido.decidir(dict(zip(generos, f)), duda), oido.ESTILOS.get(generos[c], generos[c])) for f, c in zip(p, cierto)
                 if not duda or oido.ESTILOS.get(generos[c]) in ("tumbado", "latina")]
        dichos = [d == c for d, c in casos if d]
        print(f"duda «{duda}»: decide {100 * len(dichos) / len(casos):.0f} % y acierta {100 * sum(dichos) / len(dichos):.0f} %")
    media, desvio, w = ajustar(x, y, len(generos))
    def corto(v):
        return [float(f"{n:.4g}") for n in v]
    (AQUI / "pesos.json").write_text(json.dumps({"generos": generos, "media": corto(media), "desvio": corto(desvio),
                                                "pesos": [corto(c) for c in w.T]}) + "\n")


if __name__ == "__main__":
    main()
