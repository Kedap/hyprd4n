//@ pragma ShellId hypr-bloqueo
// Pantalla de bloqueo. Lo abre bin/bloquear.sh y termina al desbloquear. Si se cae,
// Hyprland deja la pantalla cerrada y bloquear.sh pone hyprlock.
import QtQuick
import QtQuick.Effects
import M3Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pam
import Quickshell.Wayland
import Quickshell.Widgets

ShellRoot {
    id: estado

    property string clave: ""
    property string aviso: ""
    property bool fallo: false
    property bool saliendo: false
    property bool mayusculas: false
    property string distribucion: ""
    property string info: ""       // batería, modo y agentes
    property int antes: -1         // notificaciones recibidas antes de bloquear
    property int nuevas: 0
    readonly property var reproductor: {
        const con = Mpris.players.values.filter(p => p.trackTitle);
        return con.find(p => p.isPlaying) ?? con[0] ?? null;
    }
    // --- avance: del reproductor, o de la isla si él no lo dice (SimpMusic) ---
    readonly property bool ciega: !!reproductor && !(reproductor.lengthSupported && reproductor.length > 0)
    readonly property string cancion: reproductor ? [reproductor.trackTitle, reproductor.trackArtist, reproductor.trackAlbum].join("\n") : ""
    property var deIsla: null      // { cancion, segundo, dura, leido }
    readonly property bool vale: deIsla?.cancion === cancion
    readonly property real dura: !reproductor ? 0 : ciega ? (vale ? deIsla.dura : 0) : reproductor.length
    property real segundo: 0
    function medir(): void {
        segundo = !reproductor ? 0 : !ciega ? reproductor.position
            : vale ? deIsla.segundo + (reproductor.isPlaying ? (Date.now() - deIsla.leido) / 1000 : 0) : 0;
    }
    function minutos(s: real): string { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0"); }
    readonly property bool sonando: reproductor?.isPlaying ?? false
    onCancionChanged: preguntar.restart()
    onSonandoChanged: preguntar.restart()
    Timer { id: preguntar; interval: 400; onTriggered: avisos.running = true } // la isla también espera a que lleguen los datos
    Timer { interval: 1000; running: estado.reproductor !== null; repeat: true; triggeredOnStart: true; onTriggered: estado.medir() }

    // --- próxima reunión: desde una hora antes ---
    property var reuniones: []     // [{ titulo, inicio, fin }]: varias solo si coinciden
    readonly property var cercanas: reuniones.filter(r => reloj.date.getTime() / 1000 < r.fin && r.inicio - reloj.date.getTime() / 1000 <= 3600).slice(0, 3)
    function cuando(r: var): string {
        const falta = Math.ceil((r.inicio - reloj.date.getTime() / 1000) / 60);
        const hora = t => Qt.formatTime(new Date(t * 1000), "HH:mm");
        return falta > 0 ? "en " + falta + " min, a las " + hora(r.inicio) : "ahora, hasta las " + hora(r.fin);
    }
    Process {
        id: calendario
        command: [Quickshell.shellPath("../bin/proxima.py")]
        stdout: StdioCollector { onStreamFinished: { try { estado.reuniones = JSON.parse(text) ?? []; } catch (e) { estado.reuniones = []; } } }
    }
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: calendario.running = true }

    readonly property bool comprobando: pam.active
    readonly property Colores tema: Colores { nombre: "esquema-bloqueo" }
    // Polígonos de Material 3 y corazones, en otro orden en cada bloqueo
    readonly property var formas: [
        MaterialShape.Heart, MaterialShape.Cookie4Sided, MaterialShape.Sunny, MaterialShape.Pentagon, MaterialShape.Gem,
        MaterialShape.SoftBurst, MaterialShape.Diamond, MaterialShape.VerySunny, MaterialShape.Ghostish, MaterialShape.ClamShell,
        MaterialShape.Slanted, MaterialShape.Arch, MaterialShape.Triangle, MaterialShape.Flower
    ].map(f => [Math.random(), f]).sort((a, b) => a[0] - b[0]).map(x => x[1])

    function tecla(e): void {
        if (comprobando || saliendo) return;
        const ctrl = e.modifiers & Qt.ControlModifier;
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            if (clave) { aviso = ""; pam.start(); }
        } else if (e.key === Qt.Key_Escape || (ctrl && (e.key === Qt.Key_U || e.key === Qt.Key_Backspace))) clave = "";
        else if (e.key === Qt.Key_Backspace) clave = [...clave].slice(0, -1).join("");
        else if (!ctrl && /^[^\x00-\x1f\x7f-\x9f]+$/.test(e.text)) { clave += e.text; fallo = false; aviso = ""; }
    }

    // No recargar a medias si el archivo cambia con la pantalla bloqueada
    Component.onCompleted: Quickshell.watchFiles = false

    PamContext {
        id: pam
        config: "hyprlock" // el mismo de hyprlock, en /etc/pam.d
        onPamMessage: if (!responseRequired && message) estado.aviso = message
        onResponseRequiredChanged: if (responseRequired) { respond(estado.clave); estado.clave = ""; }
        onCompleted: r => {
            estado.clave = "";
            if (r === PamResult.Success) { estado.saliendo = true; salida.start(); return; }
            estado.fallo = true;
            if (!estado.aviso) estado.aviso = r === PamResult.MaxTries ? "Demasiados intentos" : "Contraseña incorrecta";
        }
        onError: e => { estado.clave = ""; estado.fallo = true; estado.aviso = "No se pudo comprobar la contraseña"; }
    }
    Timer { id: salida; interval: 260; onTriggered: { sesion.locked = false; Qt.exit(42); } } // bloquear.sh espera este código

    // Bloq Mayús y distribución: con Dvorak y latam a la vez, saber cuál escribe evita errores
    Process {
        id: teclado
        command: [Quickshell.shellPath("../bin/teclado.sh")]
        stdout: StdioCollector {
            onStreamFinished: { const [m, d] = text.trim().split("\n"); estado.mayusculas = m === "true"; estado.distribucion = d ?? ""; }
        }
    }
    Timer { interval: 700; running: true; repeat: true; triggeredOnStart: true; onTriggered: teclado.running = true }
    Process {
        id: consulta
        command: [Quickshell.shellPath("../bin/bloqueo-info.sh")]
        stdout: StdioCollector { onStreamFinished: estado.info = text.trim() }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: consulta.running = true }
    Process { // sin isla no responde y no se muestra nada
        id: avisos
        command: ["quickshell", "-p", Quickshell.shellPath("isla.qml"), "ipc", "call", "isla", "bloqueo"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { return; }
                estado.deIsla = Object.assign(d, { leido: Date.now() });
                estado.medir();
                const n = d.recibidas;
                if (estado.antes < 0 || n < estado.antes) estado.antes = n; // la isla pudo reiniciarse
                estado.nuevas = n - estado.antes;
            }
        }
    }
    Timer { interval: 10000; running: true; repeat: true; triggeredOnStart: true; onTriggered: avisos.running = true }
    SystemClock { id: reloj; precision: SystemClock.Minutes }

    WlSessionLock {
        id: sesion
        locked: true

        WlSessionLockSurface {
            id: superficie
            color: estado.tema.superficie

            component Letra: Text {
                anchors.horizontalCenter: parent.horizontalCenter
                color: estado.tema.texto
                font { family: "Google Sans Flex"; pixelSize: 18; weight: Font.Medium }
                textFormat: Text.PlainText
            }

            Image {
                id: foto
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.cache/hypr-shell/fondo-bloqueo"
                sourceSize { width: 960; height: 540 } // se desenfoca: no hace falta más
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: foto
                blurEnabled: true; blur: 1; blurMax: 48
                autoPaddingEnabled: false
                opacity: foto.status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 400 } }
            }
            Rectangle { anchors.fill: parent; color: estado.tema.superficie; opacity: 0.45 }

            Item {
                id: todo
                anchors.fill: parent
                focus: true
                Keys.onPressed: e => estado.tecla(e)
                property bool listo: false
                Component.onCompleted: { listo = true; forceActiveFocus(); }
                opacity: listo && !estado.saliendo ? 1 : 0
                scale: !listo ? 0.95 : estado.saliendo ? 1.05 : 1
                Behavior on opacity { NumberAnimation { duration: 240 } }
                Behavior on scale { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                MouseArea { anchors.fill: parent; cursorShape: estado.reproductor ? Qt.ArrowCursor : Qt.BlankCursor; onClicked: todo.forceActiveFocus() }

                Column {
                    id: centro
                    anchors.centerIn: parent
                    // Sube si hace falta: la música nunca tapa la contraseña ni su aviso
                    anchors.verticalCenterOffset: Math.min(-30, (superficie.height - height) / 2 - abajo.height - 26 - 12)
                    Letra { text: Qt.formatTime(reloj.date, "HH:mm"); color: estado.tema.acento; font { pixelSize: Math.min(208, superficie.height * 0.2); variableAxes: ({ "ROND": 100, "wdth": 125, "wght": 700 }) } } // redondo, como Pac-Man
                    Letra { text: reloj.date.toLocaleDateString(Qt.locale(), "dddd d 'de' MMMM"); color: estado.tema.suave; font.pixelSize: 23 }
                    Item { width: 1; height: 14; visible: cita.visible }
                    Column {
                        id: cita
                        visible: estado.cercanas.length > 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 6
                        Repeater {
                            model: estado.cercanas
                            Row {
                                id: reunion
                                required property var modelData
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 9
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "󰃭"; color: estado.tema.acento; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 19 } }
                                Letra { anchors { horizontalCenter: undefined; verticalCenter: parent.verticalCenter } text: reunion.modelData.titulo; width: Math.min(implicitWidth, 380); elide: Text.ElideRight; font.pixelSize: 17 }
                                Letra { anchors { horizontalCenter: undefined; verticalCenter: parent.verticalCenter } text: estado.cuando(reunion.modelData); color: estado.tema.suave; font.pixelSize: 16 }
                            }
                        }
                    }
                    Item { width: 1; height: 30 }
                    Image { // sin ~/.face no ocupa sitio
                        anchors.horizontalCenter: parent.horizontalCenter
                        source: "file://" + Quickshell.env("HOME") + "/.cache/hypr-shell/avatar.png"
                        visible: status === Image.Ready
                        width: superficie.height < 900 ? 110 : cita.visible ? 160 : 220
                        height: width
                        sourceSize { width: 220; height: 220 }
                        smooth: true; mipmap: true
                    }
                    Item { width: 1; height: 28 }

                    Rectangle {
                        id: campo
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(estado.clave ? 300 : 230, Math.min(460, letras.width + 56))
                        height: 60
                        radius: 30
                        color: estado.fallo ? estado.tema.error : estado.tema.fondo
                        transform: Translate { id: sacudida }
                        Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 200 } }
                        SequentialAnimation {
                            running: estado.fallo
                            NumberAnimation { target: sacudida; property: "x"; to: -14; duration: 60 }
                            NumberAnimation { target: sacudida; property: "x"; to: 12; duration: 80 }
                            NumberAnimation { target: sacudida; property: "x"; to: -7; duration: 80 }
                            NumberAnimation { target: sacudida; property: "x"; to: 0; duration: 90 }
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 10
                            opacity: estado.clave ? 0 : 1
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                            Text { text: estado.comprobando ? "󰔟" : "󰌾"; color: pista.color; anchors.verticalCenter: parent.verticalCenter; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 18 } }
                            Text { id: pista; text: estado.comprobando ? "Comprobando…" : "Contraseña"; color: estado.fallo ? "#ffffff" : estado.tema.suave; font { family: "Google Sans Flex"; pixelSize: 17; weight: Font.Medium } }
                        }

                        Item {
                            anchors { fill: parent; leftMargin: 22; rightMargin: 22 }
                            clip: true
                            ListView {
                                id: letras
                                readonly property real paso: 30
                                width: count * paso
                                height: parent.height
                                // Centradas; si no caben, se ve el final
                                x: width > parent.width ? parent.width - width : (parent.width - width) / 2
                                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                orientation: ListView.Horizontal
                                interactive: false
                                // Solo la cantidad: la contraseña no pasa por el modelo
                                model: ScriptModel { values: Array.from([...estado.clave].keys()) }
                                delegate: Item {
                                    id: letra
                                    required property int index
                                    width: letras.paso
                                    height: letras.height
                                    MaterialShape {
                                        id: forma
                                        anchors.centerIn: parent
                                        implicitSize: 24
                                        color: estado.tema.texto
                                        // Fija al nacer: al borrar, index vale -1 y cada aviso en el
                                        // registro delataría cuántas letras tiene la contraseña
                                        Component.onCompleted: shape = estado.formas[letra.index % estado.formas.length]
                                    }
                                    ParallelAnimation {
                                        running: true
                                        NumberAnimation { target: forma; property: "opacity"; from: 0; to: 1; duration: 120 }
                                        NumberAnimation { target: forma; property: "rotation"; from: -100; to: 0; duration: 420; easing.type: Easing.OutCubic }
                                        SequentialAnimation {
                                            NumberAnimation { target: forma; property: "scale"; from: 0; to: 1.45; duration: 170; easing.type: Easing.OutCubic }
                                            NumberAnimation { target: forma; property: "scale"; to: 1; duration: 300; easing { type: Easing.OutBack; overshoot: 2.5 } }
                                        }
                                    }
                                    ListView.onRemove: borrar.start()
                                    SequentialAnimation {
                                        id: borrar
                                        PropertyAction { target: letra; property: "ListView.delayRemove"; value: true }
                                        ParallelAnimation {
                                            NumberAnimation { target: forma; property: "opacity"; to: 0; duration: 150 }
                                            NumberAnimation { target: forma; property: "scale"; to: 0.3; duration: 150 }
                                        }
                                        PropertyAction { target: letra; property: "ListView.delayRemove"; value: false }
                                    }
                                }
                            }
                        }
                    }
                    Item { width: 1; height: 16 }
                    Letra {
                        text: estado.aviso || (estado.mayusculas ? "Bloq Mayús está activado" : " ")
                        color: estado.tema.terciario
                        font.pixelSize: 16
                    }
                }

                component Boton: Text {
                    id: boton
                    signal pulsado
                    color: estado.tema.texto
                    opacity: enabled ? (zona.containsMouse ? 0.7 : 1) : 0.35
                    scale: zona.pressed ? 0.85 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    width: 40; height: 44
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 22 }
                    MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: boton.pulsado() }
                }

                Column {
                    id: abajo
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 26 }
                    spacing: 10
                    Rectangle {
                        id: musica
                        readonly property var p: estado.reproductor
                        readonly property bool grande: superficie.height >= 900 // en pantallas bajas chocaría con la contraseña
                        visible: p !== null
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: cancion.width + (grande ? 36 : 26); height: grande ? 120 : 64; radius: 32
                        color: estado.tema.fondo
                        Row {
                            id: cancion
                            x: musica.grande ? 14 : 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: musica.grande ? 18 : 12
                            ClippingRectangle {
                                width: musica.grande ? 92 : 44; height: width; radius: 22
                                color: estado.tema.alto
                                Text { anchors.centerIn: parent; text: "󰝚"; color: estado.tema.suave; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: musica.grande ? 34 : 20 } }
                                Image { anchors.fill: parent; source: musica.p?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize { width: 184; height: 184 } }
                            }
                            Column {
                                id: datos
                                anchors.verticalCenter: parent.verticalCenter
                                width: musica.grande ? 300 : Math.min(240, Math.max(titulo.implicitWidth, autor.implicitWidth))
                                spacing: musica.grande ? 3 : 0
                                Letra { id: titulo; anchors.horizontalCenter: undefined; width: parent.width; elide: Text.ElideRight; text: musica.p?.trackTitle ?? ""; font.pixelSize: musica.grande ? 18 : 15 }
                                Letra { id: autor; anchors.horizontalCenter: undefined; width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: musica.p?.trackArtist ?? ""; color: estado.tema.suave; font.pixelSize: musica.grande ? 15 : 13 }
                                Letra { anchors.horizontalCenter: undefined; width: parent.width; elide: Text.ElideRight; visible: musica.grande && text !== "" && text !== titulo.text; text: musica.p?.trackAlbum ?? ""; color: estado.tema.suave; opacity: 0.75; font.pixelSize: 13 }
                                Item { width: 1; height: 3; visible: avance.visible }
                                Row { // sin duración solo se ve por dónde va
                                    id: avance
                                    visible: musica.grande && estado.segundo > 0
                                    width: parent.width
                                    spacing: 10
                                    component Tiempo: Letra {
                                        anchors { horizontalCenter: undefined; verticalCenter: parent.verticalCenter }
                                        color: estado.tema.suave; font { pixelSize: 12; features: { "tnum": 1 } }
                                    }
                                    Tiempo { id: va; text: (estado.ciega ? "~" : "") + estado.minutos(estado.segundo) }
                                    Rectangle {
                                        visible: estado.dura > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: datos.width - va.width - total.width - 20; height: 5; radius: 3
                                        color: estado.tema.alto
                                        Rectangle { width: parent.width * Math.min(1, estado.segundo / Math.max(1, estado.dura)); height: 5; radius: 3; color: estado.tema.acento }
                                    }
                                    Tiempo { id: total; visible: estado.dura > 0; text: estado.minutos(estado.dura) }
                                }
                            }
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                Boton { text: "󰒮"; enabled: !!musica.p?.canGoPrevious; onPulsado: musica.p.previous() }
                                Boton { text: musica.p?.isPlaying ? "󰏤" : "󰐊"; onPulsado: musica.p.togglePlaying() }
                                Boton { text: "󰒭"; enabled: !!musica.p?.canGoNext; onPulsado: musica.p.next() }
                            }
                        }
                    }
                    Item { width: 1; height: 6; visible: musica.visible }
                    Row { // batería, modo, agentes y avisos
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 22
                        Repeater {
                            model: [...estado.info.split("    "), estado.nuevas > 0 ? "󰂚 " + estado.nuevas + (estado.nuevas === 1 ? " nueva" : " nuevas") : ""].filter(x => x)
                            Row {
                                id: dato
                                required property string modelData
                                spacing: 8
                                // El icono pide su fuente: con la del texto, Qt lo toma de cualquiera que use ese
                                // código, y el robot de los agentes salía como una letra tibetana
                                Text { anchors.verticalCenter: parent.verticalCenter; text: dato.modelData.split(" ")[0]; textFormat: Text.PlainText; color: estado.tema.suave; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 18 } }
                                Letra {
                                    anchors { horizontalCenter: undefined; verticalCenter: parent.verticalCenter }
                                    text: dato.modelData.replace(/^\S+\s+/, "")
                                    color: estado.tema.suave; font.pixelSize: 16
                                }
                            }
                        }
                    }
                    Letra { text: estado.distribucion; color: estado.tema.suave; font.pixelSize: 14 }
                }
            }
        }
    }
}
