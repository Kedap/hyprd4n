//@ pragma IconTheme Tela-dark
// Isla del lab: reloj y canción que se transforman en notificación, panel
// multimedia, historial o volumen y brillo. Es también el servidor de notificaciones.
// Órdenes: quickshell -p shell/quickshell/isla.qml ipc call isla borrar|historial|media|controles|agentes|silencio
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import "pena.js" as Pena

ShellRoot {
    id: estado

    property var cola: []          // notificaciones por mostrar
    // Las que esperan un clic ceden el paso a las que caducan, y luego vuelven
    readonly property var aviso: cola.find(n => !espera(n)) ?? cola[0] ?? null
    property var historial: []     // copias: la original se cierra al salir de pantalla
    property int recibidas: 0      // en toda la sesión; el bloqueo cuenta las nuevas
    property bool silencio: false
    property string abierto: ""    // "", "media", "historial", "controles" o "agentes"
    property string pantalla: ""   // monitor donde se abrió
    readonly property string enfocada: Hyprland.focusedMonitor?.name ?? ""

    readonly property var reproductor: {
        const con = Mpris.players.values.filter(p => p.trackTitle);
        return con.find(p => p.isPlaying) ?? con[0] ?? null;
    }

    function abrir(que: string, donde: string): void {
        const igual = abierto === que && pantalla === donde;
        pantalla = donde;
        abierto = igual ? "" : que;
        if (abierto === "controles") { lector.running = true; ajustador.running = true; lista.running = true; }
    }

    // --- avance de la canción ---
    // SimpMusic no dice en Linux cuánto dura ni por dónde va: la duración llega con la
    // letra y el avance se cuenta aquí. ponytail: si adelantas dentro de SimpMusic no hay
    // forma de saberlo; se ajusta tocando el verso que suena.
    readonly property bool ciega: !!reproductor && !(reproductor.lengthSupported && reproductor.length > 0)
    readonly property bool contando: ciega && reproductor.isPlaying
    readonly property real dura: !reproductor ? 0 : ciega ? duraLetra : reproductor.length
    property real duraLetra: 0
    property string cuentaDe: ""   // canción que se está contando
    property real contado: 0       // segundos hasta "desde"
    property real desde: 0
    property real segundo: 0
    function medir(): void {
        segundo = !reproductor ? 0 : ciega ? contado + (contando ? (Date.now() - desde) / 1000 : 0) : reproductor.position;
    }
    function contarDesde(s: real): void { contado = s; desde = Date.now(); medir(); }
    onContandoChanged: { if (contando) desde = Date.now(); else contado += (Date.now() - desde) / 1000; medir(); }
    // Los datos cambian por partes: se mira cuando ya llegaron todos
    function otraCancion(): void {
        if (ciega && cancion !== cuentaDe) { cuentaDe = cancion; contarDesde(0); }
    }

    // --- letra de la canción ---
    // Solo se pide con el panel abierto: el título y el artista van a lrclib.net
    property var letra: []         // [{ t: segundos o -1, texto }]
    property string letraDe: ""    // de qué canción es "letra"
    property bool instrumental: false // se buscó y no tiene
    readonly property bool buscandoLetra: letrero.running || esperaLetra.running
    readonly property string cancion: reproductor ? [reproductor.trackTitle, reproductor.trackArtist, reproductor.trackAlbum].join("\n") : ""
    readonly property bool quiereLetra: abierto === "media" && cancion !== "" && cancion !== letraDe
    onQuiereLetraChanged: if (quiereLetra) esperaLetra.restart()
    onCancionChanged: { sigue = instrumental = false; genero = estilo = animo = duda = generoDe = ""; if (abierto === "media") esperaGenero.restart(); letra = []; letraDe = ""; duraLetra = 0; Qt.callLater(otraCancion); if (quiereLetra) esperaLetra.restart(); }
    // Al cambiar de canción los datos llegan por partes, y puedes estar pasando varias
    Timer {
        id: esperaLetra
        interval: 600
        onTriggered: {
            if (!estado.quiereLetra) return;
            if (letrero.running) { restart(); return; }
            const p = estado.reproductor;
            letrero.para = estado.cancion;
            letrero.command = ["bash", "-c", 'set -o pipefail; "$0/letras.sh" "$@" | "$0/estribillo.py" || echo "!"', Quickshell.shellPath("../bin"), p.trackTitle, p.trackArtist, p.trackAlbum, String(estado.ciega ? 0 : Math.round(p.length))];
            letrero.running = true;
        }
    }
    Process {
        id: letrero
        property string para
        stdout: StdioCollector {
            onStreamFinished: {
                if (letrero.para !== estado.cancion) return; // ya suena otra
                const lineas = text.split("\n").filter(l => l.includes("\t"));
                if (lineas[0]?.startsWith("=")) estado.duraLetra = Number(lineas.shift().slice(2));
                estado.letra = lineas.map(l => {
                    const [t, texto, coro] = l.split("\t");
                    return { t: t === "-" ? -1 : Number(t), texto: texto, coro: coro === "*" };
                });
                estado.letraDe = estado.cancion;
                estado.instrumental = !lineas.length && !text.startsWith("!"); // "!": no se pudo preguntar
                estado.afinar();
            }
        }
    }

    // --- género de la canción ---
    // También solo con el panel abierto: el título y el artista van a itunes.apple.com
    property string genero: ""
    property string estilo: ""     // cómo baila: los de Fiesta.qml
    property string animo: ""      // solo si lo eligió la persona
    readonly property bool pareceTriste: !animo && generoDe === cancion && Pena.triste(letra.map(l => l.texto))
    property string generoDe: ""
    // Si el catálogo duda, decide el sonido. Solo en los equipos que lo piden (isla_oido)
    property string duda: ""
    Process {
        id: oido
        property string para
        running: Quickshell.env("HYPR_ISLA_OIDO") === "1" && estado.duda !== "" && estado.fiesta.escucha && estado.fiesta.salida !== ""
        command: [Quickshell.shellPath("../bin/oido.py"), estado.fiesta.salida, estado.duda === "todo" ? "" : estado.duda]
        onStarted: para = estado.cancion
        stdout: SplitParser {
            onRead: linea => {
                if (oido.para !== estado.cancion || !estado.duda || memoria.running) return;
                estado.duda = "";
                Quickshell.execDetached([Quickshell.shellPath("../bin/genero.sh"), "--oido", linea, estado.reproductor.trackTitle, estado.reproductor.trackArtist]);
                estado.genero = linea === "tumbado" ? "Corridos tumbados" : linea === "latina" ? "Música latina" : "";
                estado.estilo = linea;
                estado.afinar();
            }
        }
    }
    function elegirBaile(unEstilo: string, unAnimo: string): void { // vacíos: el del catálogo, y ninguno
        if (!reproductor || memoria.running) return;
        memoria.command = [Quickshell.shellPath("../bin/genero.sh"), "--poner", unEstilo, unAnimo, reproductor.trackTitle, reproductor.trackArtist];
        memoria.running = true;
        memoria.delCatalogo = !unEstilo;
        if (unEstilo) genero = duda = "";
        if (!genero) estilo = unEstilo;
        animo = unAnimo;
        sigue = true; // se ve al momento
    }
    // Para el catálogo un beat sin letra es hip-hop, pero suena a otra cosa
    function afinar(): void {
        if (instrumental && generoDe === cancion && ["urbano", "rap"].includes(estilo)) estilo = "lofi";
        if (instrumental && fiesta.escucha) sigue = true;
    }
    Process { id: memoria; property bool delCatalogo; onExited: if (delCatalogo) estado.generoDe = "" } // se vuelve a leer
    readonly property bool quiereGenero: abierto === "media" && cancion !== "" && cancion !== generoDe
    onQuiereGeneroChanged: if (quiereGenero) esperaGenero.restart()
    Timer {
        id: esperaGenero
        interval: 600
        onTriggered: {
            if (estado.abierto !== "media" || !estado.cancion || estado.cancion === estado.generoDe) return;
            if (catalogo.running) { restart(); return; }
            catalogo.para = estado.cancion;
            catalogo.command = [Quickshell.shellPath("../bin/genero.sh"), estado.reproductor.trackTitle, estado.reproductor.trackArtist];
            catalogo.running = true;
        }
    }
    Process {
        id: catalogo
        property string para
        stdout: StdioCollector {
            onStreamFinished: {
                if (catalogo.para !== estado.cancion) return; // ya suena otra
                [estado.estilo, estado.genero, estado.animo, estado.duda] = [...text.replace("\n", "").split("\t"), "", "", "", ""];
                if (!estado.estilo) estado.duda = "todo";
                estado.generoDe = estado.cancion;
                estado.afinar();
            }
        }
    }

    // --- volumen y brillo ---
    readonly property var salida: Pipewire.defaultAudioSink
    readonly property var audio: salida?.audio ?? null
    property string nivel: ""      // lo que acaba de cambiar: "volumen" o la pantalla del brillo
    property ListModel brillos: ListModel {} // pantalla, valor (0 a 1): solo las que se dejan cambiar
    property var porPoner: ({})    // pantalla → último valor pedido
    readonly property string guion: Quickshell.shellPath("../bin/brillo.sh")

    function mostrarNivel(cual: string): void { nivel = cual; if (cual === "volumen" && abierto === "media") sigue = true; if (!sostenido) seVa.restart(); }
    property bool sostenido: false // con el puntero encima no se va
    function sostener(si: bool): void { sostenido = si; if (si) seVa.stop(); else if (nivel) seVa.restart(); }
    function ponerVolumen(v: real): void {
        if (!audio) return;
        audio.muted = false;
        audio.volume = Math.max(0, Math.min(1, v));
    }
    function ponerSalida(nombre: string): void {
        const s = salidas.find(x => x.name === nombre);
        if (s) Pipewire.preferredDefaultAudioSink = s;
    }
    function anotarBrillo(pantalla: string, v: real): void {
        for (let i = 0; i < brillos.count; i++)
            if (brillos.get(i).pantalla === pantalla) { brillos.setProperty(i, "valor", v); return; }
        brillos.append({ pantalla: pantalla, valor: v });
    }
    function ponerBrillo(pantalla: string, v: real): void {
        v = Math.max(0, Math.min(1, v));
        anotarBrillo(pantalla, v);
        porPoner[pantalla] = Math.round(v * 100);
        mandarBrillo();
    }
    // Uno a la vez y siempre el último: un monitor tarda más en responder que el puntero en moverse
    function mandarBrillo(): void {
        const pantalla = Object.keys(porPoner)[0];
        if (!pantalla || escritor.running) return;
        escritor.command = [guion, "poner", pantalla, String(porPoner[pantalla])];
        delete porPoner[pantalla];
        escritor.running = true;
    }
    Process { id: escritor; onExited: estado.mandarBrillo() }
    Process {
        id: lector
        command: [estado.guion, "listar"]
        stdout: StdioCollector {
            onStreamFinished: {
                const filas = text.trim().split("\n").filter(x => x).map(x => x.split(" "));
                for (let i = estado.brillos.count - 1; i >= 0; i--)
                    if (!filas.some(f => f[0] === estado.brillos.get(i).pantalla)) estado.brillos.remove(i);
                for (const [p, n] of filas) if (!(p in estado.porPoner)) estado.anotarBrillo(p, n / 100);
            }
        }
    }
    readonly property bool sincronizada: letra.length > 0 && letra[0].t >= 0
    readonly property int suena: { // el verso; un poco antes, para alcanzar a leerlo
        if (!sincronizada) return -1;
        const s = segundo + 0.25, l = letra;
        let i = -1;
        while (i + 1 < l.length && l[i + 1].t <= s) i++;
        return i;
    }
    // Con la canción abierta hay fiesta desde que se cambia el volumen (o se toca la carátula) hasta
    // cerrar el panel, pausar o pasar de canción; en lo instrumental, desde que empieza; y siempre en el estribillo o, si la letra no lo
    // dice, cuando la música vuelve con fuerza
    property bool sigue: false
    onAbiertoChanged: sigue = false
    onCoroChanged: if (coro) Qt.callLater(fiesta.estallar)
    readonly property bool coro: sincronizada && letra.some(l => l.coro) ? !!letra[suena]?.coro : fiesta.subidon
    readonly property Fiesta fiesta: Fiesta {
        salida: estado.salida?.name ?? ""
        escucha: estado.abierto === "media" && !estado.audio?.muted && !!estado.reproductor?.isPlaying
        activa: escucha && (estado.sigue || estado.coro)
        onEscuchaChanged: estado.sigue = escucha && estado.instrumental
        estilo: estado.estilo; animo: estado.animo
        caratula: estado.abierto === "media" ? estado.reproductor?.trackArtUrl ?? "" : ""
        deReserva: [estado.tema.acento, estado.tema.cielo, estado.tema.lila]
    }
    Timer { id: seVa; interval: estado.abierto === "media" ? 2500 : 1500; onTriggered: estado.nivel = "" }
    PwObjectTracker { objects: [estado.salida] }
    // Al arrancar o cambiar de salida el volumen llega solo: eso no se enseña
    onSalidaChanged: asentar.restart()
    Timer { id: asentar; interval: 1000; running: true }
    Connections {
        target: estado.audio
        function avisar() { if (!asentar.running && estado.abierto !== "controles") estado.mostrarNivel("volumen"); }
        function onVolumeChanged() { avisar(); }
        function onMutedChanged() { avisar(); }
    }

    // --- red, energía, luz nocturna y fondo ---
    property var ajustes: ({})     // lo que imprime bin/controles.sh estado; null es que no lo hay
    property string cambiando: ""  // el interruptor que se acaba de tocar
    readonly property string mandos: Quickshell.shellPath("../bin/controles.sh")
    function ajustar(args: var): void {
        if (cambiador.running) return;
        cambiando = args[1];
        cambiador.command = [mandos, ...args];
        cambiador.running = true;
    }
    function encenderMochila(): void { abierto = ""; Quickshell.execDetached([mandos, "alternar", "mochila"]); } // pregunta con rofi
    Process { id: cambiador; onExited: { ajustador.running = false; ajustador.running = true; } }
    Process {
        id: ajustador
        command: [estado.mandos, "estado"]
        stdout: StdioCollector { onStreamFinished: { estado.ajustes = estado.leerJson(text, estado.ajustes); estado.cambiando = ""; } }
    }
    Timer { interval: 4000; running: estado.abierto === "controles"; repeat: true; onTriggered: if (!cambiador.running) ajustador.running = true }
    readonly property var salidas: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)

    // --- próxima reunión, de la copia de Thunderbird ---
    property var reuniones: []     // [{ titulo, inicio, fin, enlace }]: varias solo si coinciden
    property int turnoReunion: 0
    property bool mirandoReunion: false // con el puntero encima no cambia
    readonly property int cualReunion: reuniones.length ? (turnoReunion % reuniones.length + reuniones.length) % reuniones.length : 0
    readonly property var reunion: reuniones[cualReunion] ?? null
    property real giro: 0          // un panel táctil manda trozos: se cambia cada 120, un paso de rueda
    function girarReunion(delta: real): void {
        giro += delta;
        const pasos = Math.trunc(giro / 120);
        giro -= pasos * 120;
        turnoReunion -= pasos;     // hacia abajo, la siguiente
    }
    Timer { interval: 10000; repeat: true; running: estado.conReunion && estado.reuniones.length > 1 && !estado.mirandoReunion; onTriggered: estado.turnoReunion++ }
    readonly property int faltan: reunion ? Math.ceil((reunion.inicio - ahora.getTime() / 1000) / 60) : 0
    readonly property bool conReunion: !!reunion && faltan <= 60 && ahora.getTime() / 1000 < reunion.fin
    readonly property string cuando: faltan > 0 ? "en " + faltan + " min" : "ahora"
    function entrarAReunion(): void { Quickshell.execDetached([Quickshell.shellPath("../bin/proxima.py"), "abrir", reunion?.enlace ?? ""]); }
    Process {
        id: calendario
        command: [Quickshell.shellPath("../bin/proxima.py")]
        stdout: StdioCollector { onStreamFinished: estado.reuniones = estado.leerJson(text, []) }
    }
    onAhoraChanged: calendario.running = true // cada minuto, con el reloj
    Component.onCompleted: calendario.running = true

    // --- agentes de tmux y escritorios de hyprghost ---
    // Solo se preguntan con el panel abierto, y una vez al abrir los controles
    property var agentes: []
    property var fantasmas: []
    property string elegido: ""    // pane del que se ven las últimas líneas
    property string lineas: ""
    property int vuelta: 0         // para que Image no use la captura anterior
    readonly property bool conAgentes: abierto === "agentes"
    onConAgentesChanged: if (!conAgentes) escribiendo = false; else { lista.running = true; ghosts.running = true; mirar(); }
    onElegidoChanged: { lineas = ""; mirar(); }
    function mirar(): void {
        if (!elegido || !conAgentes) return;
        mirador.running = false;
        mirador.command = [Quickshell.shellPath("../bin/agentes.sh"), "ver", elegido];
        mirador.running = true;
    }
    // Responder: se recuerda lo que se estaba viendo, y si cambió no se envía (bin/agentes.sh)
    readonly property var agente: agentes.find(a => a.pane === elegido) ?? null
    readonly property bool contestable: agente?.estado === "blocked"
    onContestableChanged: if (!contestable) escribiendo = false
    property bool escribiendo: false
    property string problema: ""   // por qué no se envió
    property string pregunta: ""
    property string turno: ""
    function escribir(): void { if (!contestable || !lineas) return; problema = ""; pregunta = lineas; turno = agente.turno; escribiendo = true; }
    function responder(texto: string): void {
        if (!escribiendo || cartero.running) return;
        cartero.command = [Quickshell.shellPath("../bin/agentes.sh"), "responder", elegido, turno, pregunta, texto];
        cartero.running = true;
    }
    Process {
        id: cartero
        stdout: StdioCollector { id: respuesta }
        onExited: codigo => {
            estado.problema = codigo === 0 ? "" : respuesta.text.trim() || "No se pudo enviar";
            if (codigo === 0) estado.escribiendo = false;
            else if (codigo === 3) estado.renovar = true; // vale lo que se lea a partir de ahora
            lista.running = true; estado.mirar();
        }
    }
    property bool renovar: false
    function irAlAgente(pane: string): void { abierto = ""; Quickshell.execDetached([Quickshell.shellPath("../bin/agentes.sh"), "ir", pane]); }
    function verFantasma(nombre: string): void { abierto = ""; Quickshell.execDetached([Quickshell.shellPath("../bin/agentes.sh"), "mostrar", nombre]); }
    function leerJson(texto: string, si_falla: var): var { try { return JSON.parse(texto) ?? si_falla; } catch (e) { return si_falla; } }
    Timer { interval: 2000; running: estado.conAgentes; repeat: true; onTriggered: { lista.running = true; estado.mirar(); } }
    Timer { interval: 6000; running: estado.conAgentes; repeat: true; onTriggered: ghosts.running = true }
    Process {
        id: lista
        property string antes
        command: [Quickshell.shellPath("../bin/agentes.sh"), "lista"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text !== lista.antes) { lista.antes = text; estado.agentes = estado.leerJson(text, []); } // sin cambios no se redibuja
                if (!estado.agentes.some(a => a.pane === estado.elegido)) estado.elegido = estado.agentes[0]?.pane ?? "";
            }
        }
    }
    Process { id: mirador; stdout: StdioCollector { onStreamFinished: {
        estado.lineas = text.replace(/\n+$/, "");
        if (estado.renovar && estado.escribiendo) { estado.pregunta = estado.lineas; estado.turno = estado.agente?.turno ?? ""; estado.renovar = false; }
    } } }
    Process {
        id: ghosts
        command: [Quickshell.shellPath("../bin/agentes.sh"), "fantasmas"]
        stdout: StdioCollector { onStreamFinished: { estado.vuelta++; estado.fantasmas = estado.leerJson(text, []); } }
    }

    function espera(n): bool {
        return n?.urgency === NotificationUrgency.Critical ||
            (Quickshell.env("HYPR_ISLA_AVISOS_FIJOS") === "1" && ["Claude", "Codex", "pi"].includes(n?.appName));
    }
    function quitar(n): void { cola = cola.filter(x => x !== n); }
    function icono(n): string {
        const i = n.image || n.appIcon;
        if (!i) return "";
        if (i.startsWith("/")) return "file://" + i;
        return i.includes("://") ? i : Quickshell.iconPath(i, true);
    }

    NotificationServer {
        actionsSupported: true
        imageSupported: true
        onNotification: n => {
            n.tracked = true;
            estado.recibidas++;
            const i = estado.icono(n);
            if (!n.transient) estado.historial = [{
                titulo: n.summary, texto: n.body, app: n.appName, hora: new Date(),
                icono: i.startsWith("image://qsimage") ? "" : i // esa imagen se borra con la original
            }, ...estado.historial].slice(0, 50);
            if (estado.silencio && n.urgency !== NotificationUrgency.Critical) { n.expire(); return; }
            n.closed.connect(() => estado.quitar(n));
            estado.cola = [...estado.cola, n];
        }
    }

    Connections { // Quickshell no sigue por su cuenta qué espacio especial está a la vista
        target: Hyprland
        function onRawEvent(evento: HyprlandEvent): void {
            if (!["activespecial", "fullscreen", "closewindow", "movewindow"].includes(evento.name)) return;
            Hyprland.refreshMonitors();
            Hyprland.refreshWorkspaces();
        }
    }

    IpcHandler {
        target: "isla"
        function borrar(): void { estado.historial = []; for (const n of [...estado.cola]) n.dismiss(); }
        function bloqueo(): string { // para bloqueo.qml; el avance solo lo sabe la isla si el reproductor no lo dice
            estado.medir();
            return JSON.stringify({ recibidas: estado.recibidas, cancion: estado.cancion, segundo: estado.segundo, dura: estado.dura });
        }
        function historial(): void { estado.abrir("historial", estado.enfocada); }
        function media(): void { estado.abrir("media", estado.enfocada); }
        function agentes(): void { estado.abrir("agentes", estado.enfocada); }
        function controles(): void { estado.abrir("controles", estado.enfocada); }
        function brillo(pantalla: string, valor: int): void {
            estado.anotarBrillo(pantalla, valor / 100);
            if (estado.abierto !== "controles") estado.mostrarNivel(pantalla);
        }
        function silencio(): bool { return estado.silencio = !estado.silencio; }
    }

    readonly property Colores tema: Colores {}

    SystemClock { id: reloj; precision: SystemClock.Minutes }
    readonly property date ahora: reloj.date

    Variants {
        model: Quickshell.screens
        VentanaIsla {
            required property var modelData
            screen: modelData
            raiz: estado
        }
    }
}
