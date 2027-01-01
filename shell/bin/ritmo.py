#!/usr/bin/env python3
"""Lo que suena, para que la isla baile: por cada trozo, «golpe subidón fuerza bajo tono
guitarra tono todos lleno filo nota
banda1 … banda24».

Golpe es 1 cuando entran los graves; subidón, mientras suena fuerte tras un pasaje suave; fuerza, de
0 a 1, cómo va el momento frente al último minuto; bajo y guitarra, de 0 a 1, lo fuerte que los acaban
de pulsar, cada uno con su tono, de grave a agudo; todos es 1 cuando entran
juntos; lleno, de 0 a 1, mientras la banda entera toca por encima de lo normal en la canción;
filo, de 0 a 1, mientras hay una guitarra con distorsión, y nota, de 0 a 1, la que más suena; cada banda va de 0 a 1, de graves a agudos.
  ritmo.py SALIDA   escucha lo que va a esa salida (no el micrófono) hasta que lo cierren
  ritmo.py -        lee el sonido de la entrada: s16le, mono, 8000 Hz
No guarda nada.
"""
import array
import cmath
import math
import signal
import subprocess
import sys

TASA, TROZO, VENTANA, BANDAS = 8000, 256, 512, 24
HANN = [0.5 - 0.5 * math.cos(2 * math.pi * i / VENTANA) for i in range(VENTANA)]
GIROS = [cmath.exp(-2j * math.pi * k / VENTANA) for k in range(VENTANA // 2)]
# Bandas repartidas como oímos, de 40 a 3800 Hz, con al menos una frecuencia cada una
CORTES = [3]
for _n in range(1, BANDAS + 1):
    CORTES.append(max(CORTES[-1] + 1, round(40 * (3800 / 40) ** (_n / BANDAS) * VENTANA / TASA)))
GRAVES = range(2, 11)  # 30 a 160 Hz: el bombo y el bajo


def fft(x):
    n = len(x)
    if n == 1:
        return x
    a, b, paso = fft(x[::2]), fft(x[1::2]), VENTANA // n
    t = [GIROS[i * paso] * b[i] for i in range(n // 2)]
    return [p + q for p, q in zip(a, t)] + [p - q for p, q in zip(a, t)]


class Cuerdas:
    """Cada vez que pulsan un instrumento de cuerda en esa zona: con cuánta fuerza, frente a los últimos
    segundos, y qué tan aguda es la nota (de 0 a 1). Sin el tope de los golpes: van más rápido que un bombo."""
    def __init__(self, zona, grave, aguda):
        self.zona, self.grave, self.aguda = zona, math.log(grave), math.log(aguda)
        self.antes, self.subidas, self.descanso, self.mayor = None, [], 0.0, 0.0

    def oir(self, f):
        suma = sum(f[k] for k in self.zona)
        subida = 0.0 if self.antes is None else max(0.0, suma - self.antes)
        self.antes = suma
        media = sum(self.subidas) / max(1, len(self.subidas))
        self.subidas = (self.subidas + [subida])[-32:]
        self.descanso -= TROZO / TASA
        self.mayor *= 0.995
        if len(self.subidas) < 12 or self.descanso > 0 or subida < 0.008 or subida < 0.12 * suma or subida < 1.6 * media or subida < 0.2 * self.mayor:
            return 0.0, 0.0  # lo muy flojo es el eco de otro instrumento
        self.descanso = 0.12
        self.mayor = max(self.mayor, subida)
        nota = math.log(max(self.zona, key=lambda k: f[k]))
        return max(0.3, subida / self.mayor), min(1.0, max(0.0, (nota - self.grave) / (self.aguda - self.grave)))


class Oido:
    def __init__(self):
        self.ventana = [0.0] * VENTANA
        self.techo = [-50.0] * BANDAS
        self.antes = None
        self.subidas = []
        self.descanso = 0.0
        self.bajo, self.guitarra = Cuerdas(range(2, 16), 4, 9), Cuerdas(range(16, 230), 18, 70)  # 30 a 240 y 250 a 3600 Hz
        self.reciente, self.reposo = [0.0, 0.0], 0.0
        self.medios = [0.0] * 218            # el sonido de 500 a 3900 Hz, en los últimos 2 segundos
        self.cuerpo, self.cuerpos = 0.0, []  # cuánto suena todo junto, ahora y en los últimos 20 segundos
        self.nivel = None   # volumen medio de los últimos 2 segundos, en dB
        self.minuto = []    # el nivel, cuatro veces por segundo
        self.cuenta = 0
        self.suave = 99.0   # segundos desde el último pasaje suave
        self.subidon = 0.0  # segundos que le quedan

    def trozo(self, muestras):
        self.ventana = self.ventana[TROZO:] + [m / 32768 for m in muestras]
        f = [abs(c) * 4 / VENTANA for c in fft([a * b for a, b in zip(self.ventana, HANN)])[:VENTANA // 2]]
        bandas = []
        for i in range(BANDAS):
            db = 20 * math.log10(max(f[CORTES[i]:CORTES[i + 1]]) + 1e-6)
            self.techo[i] = max(db, self.techo[i] - 0.15, -50.0)  # cada banda, contra su propio máximo
            bandas.append(max(0.0, min(1.0, 1 + (db - self.techo[i]) / 30)))
        potencia = sum((m / 32768) ** 2 for m in muestras) / TROZO
        fuerza = self.fuerza(10 * math.log10(potencia + 1e-9))
        return self.golpe(sum(f[k] for k in GRAVES)), int(self.subidon > 0), fuerza, *self.jalones(f), self.lleno(f), *self.filo(f), bandas

    def fuerza(self, db):
        dt = TROZO / TASA
        self.subidon = max(0.0, self.subidon - dt)
        self.suave += dt
        if db < -50:  # silencio: otra canción, o una pausa
            if self.nivel is not None:
                self.nivel -= 30 * dt
                if self.nivel < -60:
                    self.nivel, self.minuto, self.suave, self.subidon = None, [], 99.0, 0.0
            return 0.0
        self.nivel = db if self.nivel is None else self.nivel + (db - self.nivel) * dt / 1.0
        self.cuenta += 1
        if self.cuenta % 8 == 0:
            self.minuto = (self.minuto + [self.nivel])[-240:]
        if len(self.minuto) < 16:  # los 4 primeros segundos no hay con qué comparar
            return 0.6
        alto, bajo = max(self.minuto), min(self.minuto)
        fuerza = max(0.0, min(1.0, 1 - (alto - self.nivel) / max(6.0, alto - bajo)))
        if fuerza < 0.35:
            self.suave, self.subidon = 0.0, 0.0
        elif fuerza > 0.8 and self.suave < 5:
            self.suave, self.subidon = 99.0, 15.0
        return fuerza

    def jalones(self, f):
        bajo, guitarra = self.bajo.oir(f), self.guitarra.oir(f)
        # Todos a la vez: el bajo y las guitarras entran juntos y con ganas
        self.reciente = [nueva[0] or max(0.0, vieja - 0.34) for nueva, vieja in zip((bajo, guitarra), self.reciente)]
        self.reposo -= TROZO / TASA
        todos = int(min(self.reciente) > 0.3 and sum(self.reciente) > 1.15 and self.reposo <= 0 and (bajo[0] or guitarra[0]) > 0)
        if todos:
            self.reposo = 0.34
        return *bajo, *guitarra, todos

    def lleno(self, f):
        suma = 0.35 * sum(x * x for x in f[2:16]) + sum(x * x for x in f[16:230])
        self.cuerpo += (suma - self.cuerpo) * TROZO / TASA / 0.35
        db = 10 * math.log10(self.cuerpo + 1e-9)
        if db < -60:
            self.cuerpos = []  # silencio: otra canción, o una pausa
            return 0.0
        self.cuerpos = (self.cuerpos + [db])[-625:]
        if len(self.cuerpos) < 125:  # los 4 primeros segundos no hay con qué comparar
            return 0.0
        return max(0.0, min(1.0, (db - sorted(self.cuerpos)[len(self.cuerpos) // 2] - 0.8) / 2.2))

    def filo(self, f):
        """La distorsión llena de armónicos los huecos entre las notas: el sonido queda más parejo."""
        self.medios = [m + (x * x - m) * TROZO / TASA / 1.8 for m, x in zip(self.medios, f[32:250])]
        media = sum(self.medios) / len(self.medios)
        if media < 1e-8:
            return 0.0, 0.0
        parejo = math.exp(sum(math.log(m + 1e-12) for m in self.medios) / len(self.medios)) / media
        alta = max(range(19, 129), key=lambda k: f[k])  # de 300 a 2000 Hz
        return max(0.0, min(1.0, (parejo - 0.37) / 0.1)), math.log(alta / 19) / math.log(128 / 19)

    def golpe(self, graves):
        """Un golpe es una subida de los graves que destaca entre las del último segundo y medio."""
        subida = 0.0 if self.antes is None else max(0.0, graves - self.antes)
        self.antes = graves
        media = sum(self.subidas) / max(1, len(self.subidas))
        desvio = math.sqrt(sum((s - media) ** 2 for s in self.subidas) / max(1, len(self.subidas)))
        self.subidas = (self.subidas + [subida])[-47:]
        self.descanso -= TROZO / TASA
        # Como mucho 3 por segundo: más rápido ya es un parpadeo molesto
        # y al empezar aún no hay con qué comparar
        if len(self.subidas) < 12 or self.descanso > 0 or subida < 0.01 or subida < 0.2 * graves or subida <= media + 1.3 * desvio:
            return 0
        self.descanso = 0.33
        return 1


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if sys.argv[1] == "-":
        entrada, hijo = sys.stdin.buffer, None
    else:
        hijo = subprocess.Popen(["parec", f"--device={sys.argv[1]}.monitor", "--raw", "--format=s16le",
                                 f"--rate={TASA}", "--channels=1", "--latency-msec=30"], stdout=subprocess.PIPE)
        entrada = hijo.stdout
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    oido = Oido()
    try:
        while len(datos := entrada.read(TROZO * 2)) == TROZO * 2:
            golpe, subidon, fuerza, *cuerdas, bandas = oido.trozo(array.array("h", datos))
            print(golpe, subidon, f"{fuerza:.2f}", *(f"{c:.2f}" for c in cuerdas), *(f"{b:.2f}" for b in bandas), flush=True)
    except BrokenPipeError:
        sys.stdout = None  # la isla se cerró
    finally:
        if hijo:
            hijo.terminate()


if __name__ == "__main__":
    main()
