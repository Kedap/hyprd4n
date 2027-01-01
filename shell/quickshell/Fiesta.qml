// El pulso de la canción, para que su panel baile: el ritmo sale de bin/ritmo.py (lo que suena, no el
// micrófono, y sin guardarlo) y los colores, de la carátula.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: fiesta
    property string salida: ""
    property bool escucha: false
    property bool activa: false
    property string caratula: ""
    property var deReserva: ["white"]            // sin carátula, o si es en blanco y negro
    property real pulso: 0                       // salta en cada golpe y baja enseguida
    property int golpes: 0
    property real fuerza: 0.6                    // de un pasaje suave (0) a uno fuerte (1)
    property bool subidon: false
    property var barras: new Array(24).fill(0)   // de graves a agudos, de 0 a 1
    signal empieza

    // Cómo baila cada estilo y cada ánimo (los de bin/genero.sh): cuánto late y gira la carátula, cuánto
    // tiembla la tarjeta, cuánto crece el verso; las chispas: cuántas, qué son, a qué velocidad y hacia
    // dónde caen; y la forma de la carátula y los botones. El ánimo cambia lo que toca del estilo
    property string estilo: ""
    property string animo: ""
    readonly property var estilos: ({
        rock:        { nombre: "Rock", icono: "󰋄", late: 0.10, gira: 3, tiembla: 5, chispas: 22, rapidez: 300, peso: 380, forma: "picos", crestas: 16, onda: 9 },
        electronica: { nombre: "Electrónica", icono: "󰥛", late: 0.14, gira: 14, anillo: 0.60, barra: 1.1, cae: 0.12, rapidez: 260, peso: 0, arcoiris: true, forma: "engranaje", crestas: 12, onda: 7, caida: true },
        urbano:      { nombre: "Urbano", icono: "󰍬", late: 0.20, gira: 4, tiembla: 2, verso: 0.12, anillo: 0.50, barra: 1.1, cae: 0.07, chispas: 10, peso: 300, crestas: 7, onda: 9, hondo: 0.6, palabras: true, caida: true },
        lofi:        { nombre: "Lo-fi", icono: "󰋋", late: 0.04, gira: 0, verso: 0.04, anillo: 0.18, barra: 0.8, cae: 0.035, chispas: 2, rapidez: 35, peso: -40, vida: 2200, pieza: "nota", tinte: "#e8c39e", cuanto: 0.3, radio: 0.5, onda: 0, vinilo: true },
        latina:      { nombre: "Latina", icono: "󰉊", gira: 10, barra: 0.9, rapidez: 90, peso: 130, vida: 2200, pieza: "confeti", forma: "petalos", crestas: 8, onda: 14 },
        tumbado:     { nombre: "Tumbado", icono: "󰝱", late: 0.10, gira: 0, verso: 0.07, anillo: 0.3, cae: 0.06, chispas: 2, rapidez: 16, peso: -14, vida: 4500, pieza: "humo", radio: 0.17, onda: 0, eco: true, cuerdas: true, hondo: 1 },
        bolero:      { nombre: "Bolero", icono: "󰧱", late: 0.04, gira: 0, verso: 0.05, anillo: 0.2, barra: 0.65, cae: 0.03, chispas: 3, rapidez: 14, peso: 24, vida: 4800, pieza: "petalo", tinte: "#e0605a", cuanto: 0.62, forma: "petalos", crestas: 6, onda: 9, mece: 4, vela: true },
        anime:       { nombre: "Anime", icono: "󱝁", late: 0.16, gira: 5, tiembla: 3, verso: 0.10, anillo: 0.3, barra: 0.9, chispas: 5, rapidez: 30, peso: 34, viento: -26, vida: 4200, pieza: "sakura", arcoiris: true, radio: 0.06, onda: 0, ladea: -4, impetu: true, karaoke: true },
        calma:       { nombre: "Tranquila", icono: "󰙽", late: 0.05, gira: 2, verso: 0.04, anillo: 0.22, barra: 0.7, cae: 0.03, chispas: 5, rapidez: 45, peso: -45, vida: 2200, radio: 0.5, crestas: 12, onda: 0 },
        pop:         { nombre: "Pop", icono: "󰓎" }
    })
    readonly property var animos: ({
        melancolia: { nombre: "Melancólica", icono: "󰖗", late: 0.04, gira: 1, tiembla: 0, verso: 0.03, anillo: 0.25, barra: 0.6, cae: 0.025, chispas: 9, rapidez: 12, peso: 260, vida: 1100, pieza: "lluvia", arcoiris: false, tinte: "#8fb0e8", cuanto: 0.8 },
        romantica:  { nombre: "Romántica", icono: "󰋑", late: 0.09, gira: 3, tiembla: 0, verso: 0.06, cae: 0.05, chispas: 7, rapidez: 55, peso: -70, vida: 2200, pieza: "corazon", arcoiris: false, tinte: "#ff8fb3", cuanto: 0.5 },
        euforia:    { nombre: "Eufórica", icono: "󰈸", late: 0.20, gira: 12, tiembla: 4, verso: 0.14, anillo: 0.65, barra: 1.25, chispas: 30, rapidez: 320, peso: 200, vida: 1100, pieza: "", arcoiris: true }
    })
    readonly property var baile: Object.assign({
        late: 0.13, gira: 7, tiembla: 0, verso: 0.10, anillo: 0.40, barra: 1.0, cae: 0.09, chispas: 14, rapidez: 190, peso: 170,
        pieza: "", arcoiris: false, forma: "", radio: 0.36, crestas: 12, onda: 5, tinte: "", cuanto: 0, vida: 1100, vinilo: false, mece: 0, vela: false, eco: false, cuerdas: false, hondo: 0,
        viento: 0, ladea: 0, impetu: false, karaoke: false, palabras: false, caida: false
    }, estilos[estilo], animos[animo])

    readonly property var colores: delDisco.map(c => baile.tinte ? Qt.tint(c, Qt.alpha(baile.tinte, baile.cuanto)) : c)
    readonly property var delDisco: {
        const vivos = [...pintor.colors].filter(c => c.hslSaturation > 0.2 && c.hslLightness > 0.12 && c.hslLightness < 0.95)
            .sort((a, b) => b.hslSaturation * (1 - Math.abs(2 * b.hslLightness - 1)) - a.hslSaturation * (1 - Math.abs(2 * a.hslLightness - 1)));
        const tonos = [];
        for (const c of vivos) // tonos distintos; el círculo da la vuelta en 1
            if (tonos.length < 4 && tonos.every(t => Math.abs((t.hslHue - c.hslHue + 1.5) % 1 - 0.5) > 0.06)) tonos.push(c);
        if (!tonos.length) return deReserva;
        // Con su tono, pero claros: se leen sobre el fondo oscuro
        const r = tonos.map(c => Qt.hsla(c.hslHue, Math.max(0.55, Math.min(0.9, c.hslSaturation)), Math.max(0.64, Math.min(0.78, c.hslLightness)), 1));
        return r.length > 1 ? r : [r[0], Qt.lighter(r[0], 1.2)];
    }
    property color color: colores[golpes % colores.length]
    Behavior on color { ColorAnimation { duration: 160 } }
    ColorQuantizer { id: pintor; source: fiesta.caratula; depth: 4; rescaleSize: 64 }

    property real compas: 0.6      // segundos entre golpes
    property real ultimo: 0        // cuándo fue el último golpe o jalón, en ms
    property bool quieta: false    // el bajo calló; cuando vuelva, cae todo junto
    function atender(golpe: bool, bajo: bool): void {
        const ahora = Date.now(), va = (ahora - ultimo) / 1000;
        if (golpe || bajo) {
            if (golpe && va > 0.3 && va < 1.3) compas += (va - compas) * 0.2;
            if (quieta) { quieta = false; estallar(); }
            ultimo = ahora;
        } else if (va > 12) { quieta = false; ultimo = 0; } // ya no es una pausa
        else if (baile.caida && ultimo && va > Math.max(1.3, 2.4 * compas)) quieta = true;
    }
    property real bajo: 0          // el último jalón del bajo, apagándose
    signal jalon(fuerza: real, tono: real)
    signal punteo(fuerza: real, tono: real) // las guitarras
    property real juntos: 0        // cuando entran todos a la vez, apagándose
    signal entranTodos()
    property real filo: 0          // mientras suena una guitarra eléctrica
    signal canta(nota: real)
    Behavior on filo { NumberAnimation { duration: 400 } }
    property real muro: 0          // mientras toca la banda entera
    Behavior on muro { NumberAnimation { duration: 180 } }
    NumberAnimation { id: separa; target: fiesta; property: "juntos"; to: 0; duration: 450; easing.type: Easing.OutCubic }
    NumberAnimation { id: cede; target: fiesta; property: "bajo"; to: 0; duration: 260; easing.type: Easing.OutCubic }
    function golpear(fuerte: real): void { pulso = fuerte; golpes++; baja.restart(); }
    function estallar(): void { if (activa) { golpear(1); empieza(); } }
    onActivaChanged: if (activa) Qt.callLater(estallar); else { baja.stop(); pulso = 0; }
    onEscuchaChanged: if (!escucha) { quieta = subidon = false; ultimo = 0; muro = filo = 0; fuerza = 0.6; barras = new Array(24).fill(0); }
    NumberAnimation { id: baja; target: fiesta; property: "pulso"; to: 0; duration: 320; easing.type: Easing.OutQuad }

    Process {
        running: fiesta.escucha && fiesta.salida !== ""
        command: [Quickshell.shellPath("../bin/ritmo.py"), fiesta.salida]
        stdout: SplitParser {
            onRead: linea => {
                if (!fiesta.escucha) return;
                const [golpe, subidon, fuerza, bajo, tonoBajo, guitarra, tonoGuitarra, todos, lleno, filo, nota, ...bandas] = linea.split(" ").map(Number);
                fiesta.subidon = subidon === 1;
                fiesta.fuerza = fuerza;
                if (!fiesta.activa) return;
                fiesta.atender(golpe === 1, bajo > 0);
                fiesta.muro = lleno;
                fiesta.filo = filo;
                if (filo) fiesta.canta(nota);
                if (bajo) { fiesta.bajo = bajo; cede.restart(); fiesta.jalon(bajo, tonoBajo); }
                if (guitarra) fiesta.punteo(guitarra, tonoGuitarra);
                if (todos) { fiesta.juntos = 1; separa.restart(); fiesta.entranTodos(); }
                if (golpe) fiesta.golpear(0.45 + 0.55 * fuerza); // un pasaje suave late suave
                // Suben de golpe y caen despacio, como en un ecualizador
                fiesta.barras = bandas.map((b, i) => Math.max(b, (fiesta.barras[i] ?? 0) - fiesta.baile.cae));
            }
        }
    }
}
