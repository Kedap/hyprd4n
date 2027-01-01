"""shell/bin/oido.py: cuándo se decide y cuándo calla (con sonido inventado)."""
import array
import math
import pathlib
import subprocess
import sys

RAIZ = pathlib.Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(RAIZ / "shell/bin"))
import oido  # noqa: E402

fallos = 0


def es(nombre, bien, visto=""):
    global fallos
    print(("ok    " if bien else "FAIL  ") + nombre + ("" if bien else f"  ({visto})"))
    fallos += not bien


def p(**v):
    return {"tumbado": 0, "banda": 0, "norteno": 0, "urbano": 0, "rap": 0, "rock": 0, **v}


es("suma los géneros de un mismo estilo", oido.decidir(p(banda=0.4, norteno=0.3, rock=0.3), "") == "latina")
es("calla si no está claro", oido.decidir(p(urbano=0.3, rock=0.5, tumbado=0.2), "") is None)
es("entre lo mexicano, tumbado", oido.decidir(p(rock=0.7, tumbado=0.2, banda=0.1), "tumbado") == "tumbado")
es("entre lo mexicano, de siempre", oido.decidir(p(rock=0.5, tumbado=0.1, banda=0.4), "tumbado") == "latina")
es("entre lo mexicano, duda", oido.decidir(p(tumbado=0.4, banda=0.6), "tumbado") is None)

tono = [math.sin(2 * math.pi * 1000 * i / oido.TASA) * (1 if i % 11025 < 2000 else 0.05) for i in range(oido.TASA * 4)]
a, b = oido.potencias(tono[:1024], [v * 0.5 for v in tono[:1024]])
es("encuentra el tono", max(range(513), key=a.__getitem__) == round(1000 * 1024 / oido.TASA))
es("dos ventanas a la vez", all(abs(x / 4 - y) < 1e-6 for x, y in zip(a, b)))
r = oido.rasgos(tono)
es("tantas medidas como pesos", len(r) == 252 and all(map(math.isfinite, r)), len(r))
ritmo = r[180:204]
pulso = 50 * 8 ** (max(range(24), key=ritmo.__getitem__) / 23)
es("encuentra el ritmo", min(abs(pulso - 60), abs(pulso - 120)) < 4, pulso)  # 120, o uno de cada dos


def oir(datos):
    return subprocess.run([sys.executable, RAIZ / "shell/bin/oido.py", "-"], input=datos, capture_output=True, timeout=30)


es("en silencio no dice nada", (s := oir(bytes(oido.TASA * 2 * 16))).returncode == 0 and not s.stdout, s)
ondas = array.array("h", [int(v * 20000) for v in tono * 4]).tobytes()
s = oir(ondas)
es("dice un estilo conocido, o nada", s.returncode == 0 and s.stdout.decode().strip() in
   {"", "tumbado", "latina", "urbano", "rap", "bolero", "rock", "electronica", "pop", "lofi", "calma"}, s)
sys.exit(fallos > 0)
