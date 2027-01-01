"""shell/bin/ritmo.py: encuentra el ritmo y separa las frecuencias (con sonido inventado)."""
import array
import math
import pathlib
import random
import subprocess
import sys

GUION = pathlib.Path(__file__).resolve().parent.parent / "shell/bin/ritmo.py"
fallos = 0


def es(nombre, bien, visto=""):
    global fallos
    print(("ok    " if bien else "FAIL  ") + nombre + ("" if bien else f"  ({visto})"))
    fallos += not bien


def oir(onda, segundos=6):
    datos = array.array("h", (int(max(-1, min(1, onda(i / 8000))) * 32000) for i in range(8000 * segundos)))
    sale = subprocess.run([sys.executable, GUION, "-"], input=datos.tobytes(), capture_output=True, check=True).stdout
    filas = [[float(x) for x in f.split()] for f in sale.decode().splitlines()]
    return [i * 256 / 8000 for i, f in enumerate(filas) if f[0]], filas


azar = random.Random(1)


def cancion(t, ruido=0.1):  # bombo a 120 por minuto sobre un acorde y platillos, siempre fuerte
    b = t % 0.5
    return (0.6 * math.exp(-b * 14) * math.sin(2 * math.pi * 60 * b) + 0.12 * math.sin(2 * math.pi * 440 * t)
            + 0.12 * math.sin(2 * math.pi * 660 * t) + ruido * azar.uniform(-1, 1))


golpes, filas = oir(cancion)
saltos = [b - a for a, b in zip(golpes, golpes[1:])]
es("sigue el bombo", 9 <= len(golpes) <= 12 and all(0.44 < s < 0.56 for s in saltos), golpes)
es("todo entre 0 y 1", all(len(f) == 35 and all(0 <= x <= 1 for x in f) for f in filas))
golpes, _ = oir(lambda t: 0.5 * math.sin(2 * math.pi * 440 * t))
es("sin graves no hay golpes", len(golpes) <= 1, golpes)
golpes, filas = oir(lambda t: 0)
es("en silencio, nada", not golpes and not any(any(f[1:]) for f in filas), golpes)
golpes, _ = oir(lambda t: 0.8 * math.exp(-(t % 0.1) * 40) * math.sin(2 * math.pi * 60 * t))
es("nunca más de 3 por segundo", all(b - a > 0.32 for a, b in zip(golpes, golpes[1:])), golpes)
_, filas = oir(lambda t: 0.5 * math.sin(2 * math.pi * (80 if t % 2 < 1 else 2000) * t), 4)
graves = sum(f[13] for f in filas[20:28]) - sum(f[31] for f in filas[20:28])
agudos = sum(f[31] for f in filas[52:60]) - sum(f[13] for f in filas[52:60])
es("los graves al principio y los agudos al final", graves > 4 and agudos > 4, (graves, agudos))
_, filas = oir(lambda t: (0.06 if 6 <= t < 12 else 0.6) * math.sin(2 * math.pi * 440 * t), 18)
sube = [i * 256 / 8000 for i, f in enumerate(filas) if f[1]]
es("el subidón llega al volver la fuerza", sube and 12 < sube[0] < 14, sube[:1])
es("lo suave tiene menos fuerza", filas[340][2] < 0.3 < 0.8 < filas[-1][2], (filas[340][2], filas[-1][2]))
_, filas = oir(cancion, 12)
es("si suena siempre igual no hay subidón", not any(f[1] for f in filas))


def banda(t):  # un bajo cada 0,25 s, más rápido que el tope de los golpes, y guitarras cada segundo
    b, g = t % 0.25, t % 1
    return (0.45 * math.exp(-b * 18) * math.sin(2 * math.pi * (70 if t % 0.5 < 0.25 else 140) * b)
            + 0.3 * math.exp(-g * 9) * math.sin(2 * math.pi * 660 * g))


_, filas = oir(banda, 8)
bajos = [f[4] for f in filas if f[3]]
es("cada jalón del bajo", 26 <= len(bajos) <= 33, len(bajos))
es("y si es grave o agudo", min(bajos) < 0.3 and max(bajos) > 0.7, bajos)
es("las guitarras", 6 <= sum(1 for f in filas if f[5]) <= 12, sum(1 for f in filas if f[5]))
es("entran todos juntos", 5 <= sum(f[7] for f in filas) <= 9, [i * 256 / 8000 for i, f in enumerate(filas) if f[7]])
_, filas = oir(lambda t: (1 if 8 <= t < 11 else 0.5) * 0.6 * math.sin(2 * math.pi * 660 * t), 14)
lleno = [i * 256 / 8000 for i, f in enumerate(filas) if f[8] > 0.5]
es("la banda entera", lleno and 8 <= lleno[0] < 8.7 and 10.9 < lleno[-1] < 11.6, lleno[:1] + lleno[-1:])


def electrica(t):  # limpia al principio; a los 6 segundos, saturada
    x = math.sin(2 * math.pi * 330 * t) + 0.6 * math.sin(2 * math.pi * 415 * t)
    return 0.5 * x / 1.6 if t < 6 else 0.2 * max(-1, min(1, 30 * x)) + 0.4 * azar.uniform(-1, 1)


_, filas = oir(electrica, 12)
es("la guitarra con distorsión", max(f[9] for f in filas[60:180]) < 0.1 and min(f[9] for f in filas[300:]) > 0.5,
   (max(f[9] for f in filas[60:180]), min(f[9] for f in filas[300:])))
sys.exit(fallos > 0)
