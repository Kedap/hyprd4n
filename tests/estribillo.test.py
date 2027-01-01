"""shell/bin/estribillo.py: qué líneas marca como estribillo."""
import pathlib
import subprocess
import sys

GUION = pathlib.Path(__file__).resolve().parent.parent / "shell/bin/estribillo.py"
fallos = 0


def es(nombre, versos, esperado, cabeza=""):
    global fallos
    entra = cabeza + "".join(f"{i}.00\t{v}\n" for i, v in enumerate(versos))
    sale = subprocess.run([sys.executable, GUION], input=entra, capture_output=True, text=True, check=True).stdout
    visto = [i for i, f in enumerate(sale[len(cabeza):].splitlines()) if f.endswith("\t*")]
    bien = visto == esperado and sale.replace("\t*", "") == entra
    print(("ok    " if bien else "FAIL  ") + nombre + ("" if bien else f"  ({visto})"))
    fallos += not bien


coro = ["Vuelve a mí", "como el mar"]
es("el que vuelve", ["a", "b", "c", "d", *coro, "e", "f", "g", "h", *coro], [4, 5, 10, 11])
es("sin contar tildes, signos ni coros entre paréntesis",
   ["a", "b", "c", "d", *coro, "e", "f", "g", "h", "¡VUELVE a mi! (oh, oh)", "Cómo el mar..."], [4, 5, 10, 11])
es("con un silencio dentro", ["a", "b", "c", "d", "Vuelve a mí", "", "como el mar", "e", "f", "g", "h", *coro], [4, 5, 6, 11, 12])
es("una línea suelta repetida no basta", ["a", "b", "ya", "c", "d", "e", "ya", "f"], [])
es("repetir seguido no es volver", ["la la", "la la", "la la", "a", "b", "c", "d", "e"], [])
es("si todo se repite, nada destaca", ["a", "b", "c", "d"] * 3, [])
es("sin letra", [], [])
es("conserva la duración", ["a", "b"], [], "=\t160\n")
sys.exit(fallos > 0)
