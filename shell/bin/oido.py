#!/usr/bin/env python3
"""A qué estilo suena una canción, cuando el catálogo no lo sabe.

  oido.py SALIDA [DUDA]   escucha lo que va a esa salida (no el micrófono), de 15 en 15 segundos y como
                          mucho 45, e imprime el estilo en cuanto está claro; nada si no lo está
  oido.py - [DUDA]        lee el sonido de la entrada: s16le, mono, 22050 Hz
DUDA: "tumbado" si ya se sabe que es música mexicana reciente; vacía si puede ser cualquiera.
No guarda nada. Los pesos salen de medir unas 750 canciones de 13 géneros (oido/entrenar.py).
"""
import array
import cmath
import json
import math
import os
import pathlib
import signal
import subprocess
import sys

TASA, VENTANA, SALTO, TROZO, MELES = 22050, 1024, 512, 15, 40
ESTILOS = {"tumbado": "tumbado", "banda": "latina", "norteno": "latina", "ranchera": "latina", "cumbia": "latina",
           "urbano": "urbano", "rap": "urbano"}  # los demás se llaman igual
HANN = [0.5 - 0.5 * math.cos(2 * math.pi * i / (VENTANA - 1)) for i in range(VENTANA)]
GIROS = [cmath.exp(-2j * math.pi * k / VENTANA) for k in range(VENTANA // 2)]


def filtros():
    """Triángulos repartidos como oímos, de 30 a 10000 Hz: para cada uno, [(frecuencia, peso)…]."""
    def mel(f):
        return 2595 * math.log10(1 + f / 700)
    bordes = [700 * (10 ** ((mel(30) + (mel(10000) - mel(30)) * i / (MELES + 1)) / 2595) - 1) for i in range(MELES + 2)]
    for a, b, c in zip(bordes, bordes[1:], bordes[2:]):
        pesos = [(k, min((f - a) / (b - a), (c - f) / (c - b))) for k in range(VENTANA // 2 + 1) for f in [k * TASA / VENTANA] if a < f < c]
        total = sum(p for _, p in pesos) + 1e-9
        yield [(k, p / total) for k, p in pesos]


FILTROS = list(filtros())
COSENOS = [[math.cos(math.pi / MELES * (j + 0.5) * i) / MELES for j in range(MELES)] for i in range(20)]


def fft(x):
    n = len(x)
    if n == 2:
        return [x[0] + x[1], x[0] - x[1]]
    a, b = fft(x[::2]), fft(x[1::2])
    t = [g * v for g, v in zip(GIROS[::VENTANA // n], b)]
    return [p + q for p, q in zip(a, t)] + [p - q for p, q in zip(a, t)]


def potencias(a, b):
    """La potencia por frecuencia de dos ventanas reales, con una sola FFT."""
    f = fft([complex(x, y) for x, y in zip(a, b)])
    vuelta = [f[0]] + f[:0:-1]
    medio = VENTANA // 2 + 1
    return ([abs(p + q.conjugate()) ** 2 / 4 for p, q in zip(f[:medio], vuelta)],
            [abs(p - q.conjugate()) ** 2 / 4 for p, q in zip(f[:medio], vuelta)])


def media(v):
    return sum(v) / len(v)


def desvio(v):
    m = media(v)
    return math.sqrt(sum((x - m) ** 2 for x in v) / len(v))


def rasgos(x):
    """Timbre (cuánto suena cada zona y cuánto cambia) y ritmo (cada cuánto se repiten los golpes)."""
    nivel = math.sqrt(media([v * v for v in x])) + 1e-9
    x = [v / nivel * 0.1 for v in x]
    ventanas = [[a * b for a, b in zip(x[i:i + VENTANA], HANN)] for i in range(0, len(x) - VENTANA + 1, SALTO)]
    if len(ventanas) % 2:
        ventanas.append(ventanas[-1])
    meles = [[math.log(sum(p[k] * w for k, w in filtro) + 1e-4) for filtro in FILTROS]
             for i in range(0, len(ventanas), 2) for p in potencias(ventanas[i], ventanas[i + 1])]
    meles = meles[:(len(x) - VENTANA) // SALTO + 1]
    timbre = list(zip(*[[sum(a * b for a, b in zip(m, c)) for c in COSENOS] for m in meles]))
    bandas = list(zip(*meles))
    sube = [[max(0.0, b - a) for a, b in zip(m, n)] for m, n in zip(meles, meles[1:])]
    general = media([media(b) for b in bandas])
    r = ([media(t) for t in timbre] + [desvio(t) for t in timbre] + [desvio([b - a for a, b in zip(t, t[1:])]) for t in timbre]
         + [media(b) - general for b in bandas] + [desvio(b) for b in bandas] + [media(b) for b in zip(*sube)])
    for a, b in ((0, 8), (8, 24), (24, MELES)):  # los golpes en graves, medios y agudos, de 50 a 400 por minuto
        golpes = [media(s[a:b]) for s in sube]
        golpes = [g - media(golpes[max(0, i - 21):i + 22]) for i, g in enumerate(golpes)]
        energia = sum(g * g for g in golpes) + 1e-9
        for i in range(24):
            cada = round(TASA / SALTO * 60 / (50 * 8 ** (i / 23)))
            r.append(sum(p * q for p, q in zip(golpes[cada:], golpes)) / energia)
    return r


def parecido(r, pesos):
    """De 0 a 1, cuánto se parece a cada género."""
    n = [(v - m) / s for v, m, s in zip(r, pesos["media"], pesos["desvio"])] + [1.0]
    puntos = [sum(a * b for a, b in zip(n, p)) for p in pesos["pesos"]]
    alto = max(puntos)
    e = [math.exp(p - alto) for p in puntos]
    return {g: v / sum(e) for g, v in zip(pesos["generos"], e)}


def decidir(p, duda):
    """El estilo, o None si no está claro."""
    if duda == "tumbado":
        mexicana = sum(v for g, v in p.items() if ESTILOS.get(g) in ("tumbado", "latina"))
        parte = p["tumbado"] / (mexicana + 1e-9)
        return "tumbado" if parte > 0.5 else "latina" if parte < 0.25 else None
    suma = {}
    for g, v in p.items():
        suma[ESTILOS.get(g, g)] = suma.get(ESTILOS.get(g, g), 0) + v
    mejor = max(suma, key=suma.get)
    return mejor if suma[mejor] > 0.6 else None


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    pesos = json.loads((pathlib.Path(__file__).resolve().parents[1] / "oido/pesos.json").read_text())
    if sys.argv[1] == "-":
        entrada, hijo = sys.stdin.buffer, None
    else:
        hijo = subprocess.Popen(["parec", f"--device={sys.argv[1]}.monitor", "--raw", "--format=s16le",
                                 f"--rate={TASA}", "--channels=1"], stdout=subprocess.PIPE)
        entrada = hijo.stdout
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    os.nice(10)  # sin prisa: que no estorbe
    vistos = []
    try:
        while len(vistos) < 3 and len(datos := entrada.read(TASA * TROZO * 2)) == TASA * TROZO * 2:
            x = [v / 32768 for v in array.array("h", datos)]
            if max(map(abs, x)) < 0.001:
                continue  # silencio
            vistos.append(parecido(rasgos(x), pesos))
            estilo = decidir({g: media([v[g] for v in vistos]) for g in vistos[0]}, sys.argv[2] if len(sys.argv) > 2 else "")
            if estilo:
                print(estilo)
                break
    finally:
        if hijo:
            hijo.terminate()


if __name__ == "__main__":
    main()
