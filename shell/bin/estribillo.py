#!/usr/bin/env python3
"""Marca el estribillo: lee la salida de letras.sh y añade «<TAB>*» a las líneas que son parte de él.

Estribillo es lo que vuelve: dos líneas seguidas que se repiten, en el mismo orden, más adelante.
"""
import collections
import re
import sys
import unicodedata

MUCHO = 0.55  # si se repite más que esto de la canción, solo cuenta lo que más vuelve


def igualar(texto):
    texto = unicodedata.normalize("NFD", re.sub(r"[(\[].*?[)\]]", "", texto).lower())
    return " ".join(re.findall(r"\w+", "".join(c for c in texto if not unicodedata.combining(c))))


def estribillo(textos):
    """Los índices de las líneas del estribillo."""
    lineas = [(i, t) for i, t in enumerate(map(igualar, textos)) if t]
    pares = [(a[1], b[1]) for a, b in zip(lineas, lineas[1:])]
    donde = collections.defaultdict(list)
    for n, par in enumerate(pares):
        donde[par].append(n)
    # «La la la» seguido es una sola aparición: tiene que volver después de otra cosa
    veces = {par: 1 + sum(b - a > 3 for a, b in zip(ns, ns[1:])) for par, ns in donde.items()}
    dentro = set()
    for minimo in range(2, max(veces.values(), default=0) + 1):
        antes, dentro = dentro, {k for n, par in enumerate(pares) if veces[par] >= minimo for k in (n, n + 1)}
        if len(dentro) <= MUCHO * len(lineas):
            break
    else:
        antes = dentro
    dentro = dentro or antes
    if len(dentro) > 0.8 * len(lineas):
        return set()  # todo se repite: nada destaca
    marcadas = {lineas[n][0] for n in dentro}
    # Un silencio en medio del estribillo sigue siendo estribillo
    return marcadas | {i for i in range(1, len(textos) - 1) if not igualar(textos[i]) and {i - 1, i + 1} <= marcadas}


def main():
    filas = [f for f in sys.stdin.read().split("\n") if "\t" in f]
    cabeza = [f for f in filas if f.startswith("=")]
    versos = [f for f in filas if not f.startswith("=")]
    marcadas = estribillo([v.split("\t", 1)[1] for v in versos])
    for f in cabeza + [v + ("\t*" if i in marcadas else "") for i, v in enumerate(versos)]:
        print(f)


if __name__ == "__main__":
    main()
