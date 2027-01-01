// La isla de un monitor. La ventana no cambia de tamaño: solo la píldora, y los
// clics fuera de ella pasan a lo que haya debajo.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import "rimas.js" as Rimas

PanelWindow {
    id: ventana

    required property var raiz
    readonly property bool aqui: screen.name === raiz.enfocada
    readonly property string panel: raiz.pantalla === screen.name ? raiz.abierto : ""
    readonly property string modo: raiz.nivel && aqui && !panel ? "nivel"
        : panel || (raiz.aviso && aqui ? "aviso" : "reloj")
    // Con un panel abierto, el aviso sale en su burbuja debajo: así no te quita los controles
    readonly property bool aparte: !!raiz.aviso && aqui && !!panel
    // Lo mismo con el volumen y el brillo; el centro de control ya los enseña
    readonly property bool nivelAparte: !!raiz.nivel && aqui && !!panel && panel !== "controles"
    readonly property bool fiesta: panel === "media" && raiz.fiesta.activa
    readonly property var baile: raiz.fiesta.baile
    readonly property real pulso: fiesta ? raiz.fiesta.pulso : 0
    readonly property real muro: fiesta && baile.cuerdas ? raiz.fiesta.muro : 0 // la banda entera
    readonly property bool perreo: fiesta && raiz.estilo === "urbano"
    property real cadera: perreo ? (raiz.fiesta.golpes % 2 ? 1 : -1) * baile.cadera : 0 // de lado a lado; a medio camino, abajo
    Behavior on cadera { NumberAnimation { duration: Math.max(330, Math.min(900, 950 * ventana.raiz.fiesta.compas)); easing.type: Easing.InOutSine } } // al paso de la canción
    readonly property real agacha: perreo ? Math.max(0, baile.cadera - cadera * cadera / baile.cadera) : 0
    readonly property real hondo: fiesta ? raiz.fiesta.bajo * baile.hondo : 0 // el jalón del bajo
    readonly property bool conAviso: modo === "aviso" || aparte
    readonly property bool esPanel: modo === "media" || modo === "historial" || modo === "controles" || modo === "agentes"
    readonly property var cara: ({ reloj: vReloj, aviso: vAviso, media: vMedia, historial: vHistorial, controles: vControles, agentes: vAgentes, nivel: vNivel })[modo]
    // Con una sola acción, el clic es esa: así los avisos de los agentes llevan a su terminal
    readonly property var accion: {
        const a = conAviso ? raiz.aviso.actions : [];
        return a.find(x => x.identifier === "default") ?? (a.length === 1 ? a[0] : null);
    }
    readonly property bool agente: accion?.identifier === "go" // bin/tmux-agent
    readonly property bool critica: conAviso && raiz.aviso.urgency === 2 && !agente // rojo: solo lo grave

    anchors.top: true
    implicitWidth: Math.max(520, Math.min(820, screen.width * 0.43)) // sin llegar a los lados de la barra
    implicitHeight: 740 // el panel más alto y sus burbujas
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "isla"
    // Encima de la barra, que está en Top para que los menús de la bandeja no queden tras las
    // ventanas. Sobre una app a pantalla completa solo se ven los avisos, el volumen y el brillo.
    readonly property HyprlandMonitor pantalla: Hyprland.monitorFor(screen)
    readonly property string especial: pantalla?.lastIpcObject.specialWorkspace?.name ?? ""
    readonly property bool tapada: Hyprland.workspaces.values.some(w =>
        (w === pantalla?.activeWorkspace || w.name === especial) && w.toplevels.values.some(t => t.wayland?.fullscreen))
    // En un espacio especial Hyprland oculta la barra, pero no la isla: se oculta ella
    readonly property bool oculta: tapada && !conAviso && modo !== "nivel"
    WlrLayershell.layer: oculta ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: esPanel ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { item: ventana.oculta ? null : isla; Region { item: burbuja } Region { item: burbujaNivel } }

    // El panel de música se viste con los colores de la carátula
    readonly property bool enDisco: panel === "media"
    property color tono: enDisco ? raiz.fiesta.colores[0] : raiz.tema.acento
    property color fondo: enDisco ? Qt.tint(raiz.tema.fondo, Qt.hsla(raiz.fiesta.colores[0].hslHue, 0.38, 0.13, 0.8)) : raiz.tema.fondo
    readonly property color alto: enDisco ? Qt.tint(raiz.tema.alto, Qt.alpha(tono, 0.16)) : raiz.tema.alto
    readonly property color sobreTono: enDisco ? Qt.hsla(tono.hslHue, 0.6, 0.11, 1) : raiz.tema.sobreAcento
    Behavior on tono { ColorAnimation { duration: 400 } }
    Behavior on fondo { ColorAnimation { duration: 400 } }

    readonly property color colorAviso: critica ? raiz.tema.error : agente ? Qt.tint(raiz.tema.fondo, Qt.alpha(raiz.tema.lila, 0.18)) : raiz.tema.fondo

    HyprlandFocusGrab { // un clic fuera cierra el panel
        windows: [ventana]
        active: ventana.esPanel
        onCleared: ventana.raiz.abierto = ""
    }

    component Letra: Text {
        color: ventana.raiz.tema.texto
        font { family: "Google Sans Flex"; pixelSize: 15; weight: Font.Medium }
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component Tiempo: Text { // minutos de la canción
        color: ventana.raiz.tema.suave
        font { family: "Google Sans Flex"; pixelSize: 13; weight: Font.Medium; features: { "tnum": 1 } }
    }
    component Velo: Rectangle { // desvanece un borde de la letra
        property bool arriba
        width: parent.width; height: 30; z: 2
        opacity: ventana.fiesta ? 0 : 1 // detrás ya no hay un color liso
        Behavior on opacity { NumberAnimation { duration: 300 } }
        rotation: arriba ? 0 : 180
        gradient: Gradient {
            GradientStop { position: 0; color: ventana.fondo }
            GradientStop { position: 1; color: Qt.alpha(ventana.fondo, 0) }
        }
    }
    component Dibujo: Image { // los iconos de la barra
        property string nombre
        source: "file://" + Quickshell.env("HOME") + "/.cache/hypr-shell/iconos/" + nombre + ".svg"
    }
    component Ficha: Rectangle { // una opción con su icono
        id: ficha
        property string icono
        property string texto
        property bool activa: false
        signal pulsada
        implicitWidth: dentro.implicitWidth + 20; implicitHeight: 30
        radius: height / 2
        color: activa ? ventana.tono : ventana.alto
        opacity: toque.containsMouse ? 0.85 : 1
        Behavior on color { ColorAnimation { duration: 200 } }
        readonly property color tinta: activa ? ventana.sobreTono : ventana.raiz.tema.texto
        Row {
            id: dentro
            anchors.centerIn: parent
            spacing: 5
            Text { anchors.verticalCenter: parent.verticalCenter; text: ficha.icono; color: ficha.tinta; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 14 } }
            Letra { anchors.verticalCenter: parent.verticalCenter; text: ficha.texto; color: ficha.tinta; font.pixelSize: 13 }
        }
        MouseArea { id: toque; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ficha.pulsada() }
    }
    component Boton: Item {
        id: boton
        property alias glifo: g.text
        property bool principal: false
        property real onda: 0
        property var baile: null // la forma del género, en el panel de música
        signal pulsado
        implicitWidth: 72; implicitHeight: 42
        scale: zona.pressed ? 0.92 : 1
        opacity: enabled ? (zona.containsMouse ? 0.85 : 1) : 0.4
        Behavior on scale { NumberAnimation { duration: 120 } }
        Ondulado {
            anchors.fill: parent
            radio: height / 2
            forma: boton.baile?.forma ?? ""
            crestas: boton.baile ? Math.round(boton.baile.crestas * 0.85) : 10
            onda: boton.onda * (boton.baile ? boton.baile.onda / 5 : 1)
            color: boton.principal ? ventana.tono : ventana.alto
            Behavior on onda { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
        }
        Text {
            id: g
            anchors.centerIn: parent
            font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 21 }
            color: boton.principal ? ventana.sobreTono : ventana.raiz.tema.texto
        }
        MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: boton.pulsado() }
    }
    // Pac-Man es el control: se arrastra o se mueve con la rueda, y se come el camino
    component Nivel: Item {
        id: nivel
        property string dibujo
        property string nombre
        property color tono
        property real valor: 0       // de 0 a 1
        property bool apagado: false
        property bool elegido: false // con el teclado
        signal movido(real v)
        signal pulsado               // clic en el dibujo
        implicitHeight: 54
        readonly property real recorrido: camino.width - cabeza.width
        // Al arrastrar va pegado al puntero; lo demás llega con suavidad
        property real visto: valor
        Behavior on visto { enabled: !arrastre.pressed; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Rectangle { anchors { fill: parent; margins: -8; topMargin: -4; bottomMargin: -4 } radius: 20; color: ventana.raiz.tema.alto; opacity: nivel.elegido ? 0.45 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
        Dibujo {
            id: simbolo
            anchors { left: parent.left; leftMargin: 2; verticalCenter: camino.verticalCenter }
            nombre: nivel.dibujo
            sourceSize { width: 24; height: 24 }
            TapHandler { onTapped: nivel.pulsado() }
        }
        Letra {
            anchors { left: camino.left; leftMargin: 2; right: cifra.left; rightMargin: 12; top: parent.top }
            text: nivel.nombre; color: ventana.raiz.tema.suave; font.pixelSize: 13
        }
        Letra {
            id: cifra
            anchors { right: camino.right; rightMargin: 2; top: parent.top }
            text: Math.round(nivel.valor * 100) + " %"; font { pixelSize: 13; weight: Font.Bold; features: { "tnum": 1 } }
        }
        Item {
            id: camino
            anchors { left: simbolo.right; leftMargin: 14; right: parent.right; bottom: parent.bottom }
            height: 30
            opacity: nivel.apagado ? 0.4 : 1
            Rectangle { anchors.fill: parent; radius: height / 2; color: ventana.raiz.tema.alto }
            Rectangle { // lo comido
                width: cabeza.x + cabeza.width; height: parent.height; radius: height / 2
                color: Qt.alpha(nivel.tono, 0.3)
            }
            Repeater {
                model: 16
                Rectangle {
                    required property int index
                    readonly property bool ultima: index === 15
                    x: cabeza.width / 2 + nivel.recorrido * (index + 1) / 16 - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: ultima ? 9 : 4; height: width; radius: width / 2 // la última es la grande
                    color: "#fff0cc" // el de iconos/bolita.svg
                    visible: x > cabeza.x + cabeza.width - 7
                }
            }
            Item {
                id: cabeza
                x: nivel.recorrido * nivel.visto
                width: 30; height: 30
                readonly property bool cerrada: Math.floor(nivel.visto * 32) % 2 !== 0 // una vez por bolita
                Dibujo { anchors { fill: parent; margins: 3 } nombre: "pacman"; visible: !parent.cerrada; sourceSize { width: 48; height: 48 } }
                Dibujo { anchors { fill: parent; margins: 3 } nombre: "pacman-cerrado"; visible: parent.cerrada; sourceSize { width: 48; height: 48 } }
            }
            MouseArea {
                id: arrastre
                anchors { fill: parent; topMargin: -6; bottomMargin: -6 }
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function llevar(x) { nivel.movido(Math.max(0, Math.min(1, (x - cabeza.width / 2) / nivel.recorrido))); }
                onPressed: e => llevar(e.x)
                onPositionChanged: e => { if (pressed) llevar(e.x); }
            }
        }
        // De 2 en 2 con la rueda; un panel táctil manda trozos más pequeños
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => nivel.movido(Math.max(0, Math.min(1, nivel.valor + e.angleDelta.y / 120 * 0.02)))
        }
    }
    component NivelVolumen: Nivel {
        dibujo: apagado ? "volumen-mudo" : "volumen"
        nombre: apagado ? "Silenciado" : ventana.raiz.salida?.description || "Volumen"
        tono: ventana.raiz.tema.cielo
        valor: Math.min(1, ventana.raiz.audio?.volume ?? 0)
        apagado: ventana.raiz.audio?.muted ?? true
        onMovido: v => ventana.raiz.ponerVolumen(v)
        onPulsado: if (ventana.raiz.audio) ventana.raiz.audio.muted = !ventana.raiz.audio.muted
    }
    component NivelBrillo: Nivel {
        property string pantalla
        dibujo: "brillo"
        nombre: /^(eDP|LVDS|DSI)/.test(pantalla) ? "Laptop" : Quickshell.screens.find(s => s.name === pantalla)?.model || pantalla
        tono: ventana.raiz.tema.mantequilla
        onMovido: v => ventana.raiz.ponerBrillo(pantalla, v)
    }

    // Cada cara de la isla: se funde al entrar y al salir mientras la píldora cambia
    component Cara: Item {
        property bool visibleAhora: ventana.cara === this || (ventana.aparte && this === vAviso)
        anchors.horizontalCenter: parent.horizontalCenter
        width: implicitWidth; height: implicitHeight
        opacity: visibleAhora ? 1 : 0
        scale: visibleAhora ? 1 : 0.94
        visible: opacity > 0
        enabled: visibleAhora
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    }

    Rectangle {
        id: burbuja
        anchors.horizontalCenter: parent.horizontalCenter
        y: isla.y + isla.height + 8
        width: ventana.aparte ? vAviso.implicitWidth : 0
        height: ventana.aparte ? vAviso.implicitHeight : 0
        radius: Math.min(height / 2, 28)
        color: ventana.colorAviso
        clip: true
        visible: height > 0
        Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    }

    Rectangle { // volumen y brillo con un panel abierto: debajo, para no tapar la letra
        id: burbujaNivel
        readonly property bool volumen: vNivel.cual === "volumen"
        readonly property bool mudo: volumen && (ventana.raiz.audio?.muted ?? true)
        readonly property color tono: ventana.fiesta ? ventana.raiz.fiesta.color : !volumen ? ventana.raiz.tema.mantequilla : ventana.enDisco ? ventana.tono : ventana.raiz.tema.cielo
        readonly property real valor: {
            if (volumen) return Math.min(1, ventana.raiz.audio?.volume ?? 0);
            for (let i = 0; i < ventana.raiz.brillos.count; i++)
                if (ventana.raiz.brillos.get(i).pantalla === vNivel.cual) return ventana.raiz.brillos.get(i).valor;
            return 0;
        }
        anchors.horizontalCenter: parent.horizontalCenter
        y: isla.y + isla.height + 8 + (burbuja.visible ? burbuja.height + 8 : 0)
        width: isla.width
        height: ventana.nivelAparte ? 60 : 0
        radius: Math.min(height / 2, 28)
        color: ventana.fondo
        border { width: ventana.fiesta ? 2 + ventana.pulso : 0; color: tono }
        clip: true
        visible: height > 0
        Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
        Dibujo {
            id: simboloNivel
            anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
            nombre: !burbujaNivel.volumen ? "brillo" : burbujaNivel.mudo ? "volumen-mudo" : "volumen"
            sourceSize { width: 24; height: 24 }
            TapHandler { enabled: burbujaNivel.volumen && !!ventana.raiz.audio; onTapped: ventana.raiz.audio.muted = !ventana.raiz.audio.muted }
        }
        Pasillo {
            anchors { left: simboloNivel.right; leftMargin: 12; right: cifraNivel.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            height: implicitHeight
            valor: burbujaNivel.valor; apagado: burbujaNivel.mudo
            activo: ventana.nivelAparte
            tono: burbujaNivel.tono; pulso: ventana.pulso
            onMovido: v => burbujaNivel.volumen ? ventana.raiz.ponerVolumen(v) : ventana.raiz.ponerBrillo(vNivel.cual, v)
            onComido: donde => restos.estallar(x + donde, burbujaNivel.height / 2, 14)
        }
        Letra {
            id: cifraNivel
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
            width: 74; horizontalAlignment: Text.AlignRight
            text: Math.round(burbujaNivel.valor * 100) + " %"
            color: burbujaNivel.tono
            font { pixelSize: 24; weight: Font.Black; features: { "tnum": 1 } }
            transformOrigin: Item.Right
            scale: 1 + 0.12 * ventana.pulso
        }
        Chispas { id: restos; anchors.fill: parent; activa: !!ventana.panel; color: burbujaNivel.tono }
        HoverHandler { onHoveredChanged: ventana.raiz.sostener(hovered) }
    }

    Rectangle {
        id: isla
        visible: !ventana.oculta
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        width: ventana.cara.implicitWidth
        height: ventana.cara.implicitHeight
        radius: Math.min(height / 2, 28)
        color: ventana.aparte || ventana.enDisco ? ventana.fondo : ventana.colorAviso
        clip: true
        focus: true
        border { width: ventana.fiesta ? 2 + 2 * Math.max(ventana.pulso, 1.5 * ventana.muro) : 0; color: ventana.raiz.fiesta.color }
        Keys.onEscapePressed: ventana.raiz.abierto = ""
        Keys.onPressed: e => { if (ventana.modo === "controles") vControles.tecla(e); else if (ventana.modo === "media") vMedia.tecla(e); else if (ventana.modo === "agentes") panelAgentes.tecla(e); }
        // Curva "expressive" de Material 3: se pasa un poco y vuelve
        Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1] } }
        Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1] } }
        Behavior on color { ColorAnimation { duration: 250 } }

        // --- reloj y canción ---
        Cara {
            id: vReloj
            implicitWidth: filaReloj.implicitWidth + 36
            // Lo que queda para el título de la reunión y la canción. Si no caben, cede primero la
            // canción: sin esto la isla se recortaba por los dos lados. 20 son del rebote al cambiar
            readonly property bool suena: ventana.raiz.reproductor !== null
            readonly property real libre: ventana.width - 36 - 20 - ladoFecha.width - (suena ? 16 + 19 + 7 : 0)
                - (ventana.raiz.conReunion ? 16 + letraCuando.width + 7 + (numReunion.visible ? numReunion.width + 7 : 0) + (botonReunion.visible ? botonReunion.width + 7 : 0) : 0)
            // Se miden aparte: Qt no calcula el implicitWidth de un texto que empieza con ancho 0
            TextMetrics { id: medidaReunion; font: letraReunion.font; text: letraReunion.text }
            TextMetrics { id: medidaCancion; font: letraCancion.font; text: letraCancion.text }
            readonly property real anchoTitulo: ventana.raiz.conReunion ? Math.max(0, Math.min(Math.ceil(medidaReunion.advanceWidth) + 1, 170, libre - (suena ? 40 : 0))) : 0
            readonly property real anchoCancion: Math.max(0, Math.min(Math.ceil(medidaCancion.advanceWidth) + 1, 210, libre - anchoTitulo))
            implicitHeight: 38
            Row {
                id: filaReloj
                anchors.centerIn: parent
                spacing: 16
                Row {
                    id: ladoFecha
                    spacing: 8
                    Letra { text: Qt.formatTime(ventana.raiz.ahora, "HH:mm"); font { pixelSize: 16; weight: Font.Bold } }
                    Letra { text: ventana.raiz.ahora.toLocaleDateString(Qt.locale(), "ddd d MMM"); font.pixelSize: 16 }
                    Text {
                        visible: ventana.raiz.silencio
                        text: "󰂛"; color: ventana.raiz.tema.suave
                        font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 16 }
                    }
                    TapHandler { onTapped: ventana.raiz.abrir("historial", ventana.screen.name) }
                }
                Row { // la cámara abre la videollamada
                    visible: ventana.raiz.conReunion
                    spacing: 7
                    HoverHandler { onHoveredChanged: ventana.raiz.mirandoReunion = hovered }
                    WheelHandler { // a mano, si coinciden varias. Qt llama TouchPad a cualquier rueda en Wayland
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: e => ventana.raiz.girarReunion(e.angleDelta.y || e.angleDelta.x)
                    }
                    Letra {
                        id: numReunion
                        visible: ventana.raiz.reuniones.length > 1
                        text: (ventana.raiz.cualReunion + 1) + "/" + ventana.raiz.reuniones.length
                        color: ventana.raiz.tema.suave; font { pixelSize: 12; features: { "tnum": 1 } }
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Letra { id: letraReunion; text: ventana.raiz.reunion?.titulo ?? ""; width: vReloj.anchoTitulo; anchors.verticalCenter: parent.verticalCenter }
                    Letra { id: letraCuando; text: ventana.raiz.cuando; color: ventana.raiz.faltan <= 10 ? ventana.raiz.tema.mantequilla : ventana.raiz.tema.suave; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                    Rectangle {
                        id: botonReunion
                        visible: !!ventana.raiz.reunion?.enlace
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34; height: 24; radius: 12
                        color: ventana.raiz.tema.acento
                        Text { anchors.centerIn: parent; text: "󰕧"; color: ventana.raiz.tema.sobreAcento; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 16 } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ventana.raiz.entrarAReunion() }
                    }
                }
                Row {
                    visible: vReloj.suena
                    spacing: 7
                    opacity: ventana.raiz.reproductor?.isPlaying ? 1 : 0.55
                    Dibujo {
                        nombre: "musica"
                        sourceSize { width: 19; height: 19 }
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Letra { id: letraCancion; text: ventana.raiz.reproductor?.trackTitle ?? ""; width: vReloj.anchoCancion }
                    TapHandler { onTapped: ventana.raiz.abrir("media", ventana.screen.name) }
                    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: ventana.raiz.reproductor?.togglePlaying() }
                }
            }
        }

        // --- notificación ---
        Cara {
            id: vAviso
            parent: ventana.aparte ? burbuja : isla
            // Guarda la última para que no se vacíe mientras se desvanece
            property var n: null
            readonly property var nueva: ventana.raiz.aviso
            property string titulo: ""
            property string texto: ""
            property string imagen: ""
            property bool agente: false
            readonly property bool espera: ventana.raiz.espera(n)
            function leer() {
                if (!nueva) return;
                n = nueva; titulo = n.summary; imagen = ventana.raiz.icono(n);
                agente = n.actions.length === 1 && n.actions[0].identifier === "go"; // ventana.agente aún puede ser el del anterior
                texto = n.body.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim();
                if (ventana.aqui) { plazo.interval = duracion; plazo.restart(); }
                cruce.restart();
            }
            onNuevaChanged: leer()
            Component.onCompleted: leer()
            Connections { target: vAviso.nueva; function onSummaryChanged() { vAviso.leer(); } function onBodyChanged() { vAviso.leer(); } }

            readonly property int duracion: n?.expireTimeout > 0 ? n.expireTimeout : n?.urgency === 0 ? 3000 : 6000
            implicitWidth: 440
            implicitHeight: Math.max(62, filaAviso.implicitHeight + 24) + (carril.visible ? 14 : 0)
            RowLayout {
                id: filaAviso
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: carril.visible ? -7 : 0; leftMargin: 18; rightMargin: vAviso.agente ? 12 : 20 }
                spacing: 14
                Dibujo { visible: vAviso.agente; nombre: "robot"; sourceSize { width: 36; height: 36 } }
                ClippingRectangle {
                    visible: vAviso.imagen !== "" && !vAviso.agente
                    implicitWidth: 38; implicitHeight: 38; radius: 11
                    color: "transparent"
                    Image { anchors.fill: parent; source: vAviso.imagen; fillMode: Image.PreserveAspectCrop; sourceSize { width: 76; height: 76 } }
                }
                ColumnLayout {
                    spacing: 1
                    Letra { Layout.fillWidth: true; text: vAviso.titulo; font.weight: Font.Bold; color: vAviso.agente ? ventana.raiz.tema.lila : ventana.critica ? "#ffffff" : ventana.raiz.tema.texto }
                    Letra {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: vAviso.texto
                        color: ventana.critica ? "#ffffff" : ventana.raiz.tema.suave
                        font.pixelSize: 14; wrapMode: Text.Wrap; maximumLineCount: 3
                    }
                }
                Letra { visible: ventana.raiz.cola.length > 1; text: "+" + (ventana.raiz.cola.length - 1); color: ventana.critica ? "#ffffff" : ventana.raiz.tema.suave; font.pixelSize: 13 }
                Rectangle { // el clic en cualquier parte hace lo mismo: esto dice qué
                    visible: vAviso.agente
                    implicitWidth: 58; implicitHeight: 36; radius: 18
                    color: ventana.raiz.tema.lila
                    Letra { anchors.centerIn: parent; text: "Ir"; color: ventana.raiz.tema.superficie; font.weight: Font.Bold }
                }
            }
            // Pac-Man se come el tiempo que le queda al aviso. Si es un agente que
            // espera, no hay tiempo: persigue una vez a un fantasma y se van los dos.
            Item {
                id: carril
                property real avance: 0
                readonly property int bolitas: 22
                readonly property real paso: width / bolitas
                readonly property real cabeza: avance * (width + 60) - 10
                visible: !vAviso.espera || (vAviso.agente && avance < 1)
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 22; rightMargin: 22; bottomMargin: 7 }
                height: 14
                clip: true
                NumberAnimation on avance { id: cruce; from: 0; to: 1; duration: vAviso.espera ? 3200 : vAviso.duracion; paused: running && encima.hovered && !vAviso.espera }
                Repeater {
                    model: carril.bolitas
                    Rectangle {
                        required property int index
                        x: (index + 0.5) * carril.paso - 2; anchors.verticalCenter: parent.verticalCenter
                        width: 4; height: 4; radius: 2
                        color: "#fff0cc" // el de iconos/bolita.svg
                        visible: x > carril.cabeza + 6
                    }
                }
                Dibujo { nombre: "asustado-1"; visible: vAviso.espera; x: carril.cabeza + 26; width: 14; height: 14; sourceSize { width: 28; height: 28 } }
                Item {
                    x: carril.cabeza - 7; width: 14; height: 14
                    // Abre y cierra la boca una vez por bolita
                    readonly property bool cerrada: Math.floor(2 * carril.cabeza / carril.paso) % 2 !== 0
                    Dibujo { anchors.fill: parent; nombre: "pacman"; visible: !parent.cerrada; sourceSize { width: 28; height: 28 } }
                    Dibujo { anchors.fill: parent; nombre: "pacman-cerrado"; visible: parent.cerrada; sourceSize { width: 28; height: 28 } }
                }
            }
            HoverHandler {
                id: encima
                // Con el puntero encima no se va; al quitarlo sigue con lo que le quedaba
                onHoveredChanged: {
                    if (hovered) { plazo.stop(); return; }
                    plazo.interval = Math.max(600, (1 - carril.avance) * vAviso.duracion); plazo.start();
                }
            }
            // Clic: la acción de la app, si tiene; si no, la descarta. Clic derecho: descartarla.
            TapHandler {
                onTapped: {
                    const n = ventana.raiz.aviso, a = ventana.accion;
                    if (a) a.invoke(); else n?.dismiss();
                    if (a && ventana.raiz.aviso === n) n.dismiss();
                }
            }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: ventana.raiz.aviso?.dismiss() }
        }
        Timer {
            id: plazo
            onTriggered: if (ventana.raiz.aviso && !vAviso.espera) ventana.raiz.aviso.expire()
        }

        // --- multimedia ---
        Cara {
            id: vMedia
            readonly property var p: ventana.raiz.reproductor
            readonly property bool abierta: ventana.modo === "media"
            readonly property bool conLetra: ventana.raiz.letra.length > 0
            readonly property bool ciega: ventana.raiz.ciega // no dice por dónde va
            readonly property real dura: ventana.raiz.dura
            readonly property bool movible: dura > 0 && (ciega || (!!p?.canSeek && !!p?.positionSupported))
            onPChanged: if (!p && ventana.raiz.abierto === "media") ventana.raiz.abierto = ""
            function ir(s) {
                if (!movible) return;
                s = Math.max(0, Math.min(dura - 1, s));
                if (ciega) ventana.raiz.contarDesde(s); else p.position = s;
                ventana.raiz.medir();
            }
            function minutos(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
            function tecla(e) {
                if (e.key === Qt.Key_Space) p?.togglePlaying();
                else if (e.key === Qt.Key_Left) ir(ventana.raiz.segundo - 5);
                else if (e.key === Qt.Key_Right) ir(ventana.raiz.segundo + 5);
                else return;
                e.accepted = true;
            }
            implicitWidth: ventana.fiesta ? 540 : 460
            readonly property int suelo: ventana.fiesta && ventana.baile.cuerdas ? 78 : 0 // donde va el bajo
            implicitHeight: cuerpo.implicitHeight + 36 + suelo
            // position no avisa sola: se pregunta solo con el panel abierto
            property bool eligiendo: false // el estilo y el ánimo de la canción
            onAbiertaChanged: { eligiendo = false; ventana.raiz.medir(); }
            FrameAnimation { running: vMedia.abierta && !!vMedia.p?.isPlaying; onTriggered: { vMedia.p.positionChanged(); ventana.raiz.medir(); } }

            // "clip" corta en rectángulo: las esquinas redondas se recortan aparte
            Rectangle { id: moldeFiesta; anchors.fill: parent; radius: isla.radius; layer.enabled: ventana.fiesta; visible: false }
            Item { // la fiesta, detrás de todo
                anchors.fill: parent
                layer.enabled: visible
                layer.effect: MultiEffect { maskEnabled: true; maskSource: moldeFiesta; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                opacity: !ventana.fiesta ? 0 : ventana.raiz.fiesta.quieta ? 0.25 : 1 // sin bajo, a media luz
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Cuerdas {
                    id: cuerdas
                    visible: ventana.baile.cuerdas
                    readonly property Item verso: vMedia.conLetra && versos.sincronizada ? versos.currentItem : null
                    anchors.fill: parent
                    centro: vMedia.conLetra ? cuerpo.y + versos.y + versos.height / 2 : height - 82 - vMedia.suelo
                    empuje: ventana.hondo; muro: ventana.muro; abre: Math.max(ventana.raiz.fiesta.juntos, 0.8 * ventana.muro)
                    // Dónde cae cada hueco entre versos, y cuánto mide el que queda de su lado
                    readonly property var contorno: {
                        if (!verso) return null;
                        const mide = i => versos.itemAtIndex(versos.suena + i), alto = i => mide(i)?.height ?? 37, ancho = i => (mide(i)?.contentWidth ?? 120) * (i ? 0.64 : 1);
                        const medio = verso.height / 2, sep = versos.spacing, r = { alturas: [], anchos: [] };
                        for (const lado of [-1, 1]) {
                            const uno = medio + sep + alto(lado), h = [medio + 7, uno + sep / 2, uno + sep * 1.5 + alto(2 * lado)], a = [ancho(0), Math.max(ancho(lado), ancho(0) * 0.7), ancho(2 * lado)];
                            r.alturas.push(...(lado < 0 ? h.reverse() : h).map(v => v * lado)); r.anchos.push(...(lado < 0 ? a.reverse() : a));
                        }
                        return r;
                    }
                    tope: conLetra ? versos.height / 2 : height
                    alturas: contorno?.alturas ?? []; anchos: contorno?.anchos ?? []
                    // La letra solo dice cuándo empieza cada verso: dentro de él, se calcula por lo que se tarda en cantar
                    readonly property var cantado: verso && (visible || ventana.baile.karaoke || ventana.baile.palabras) ? ventana.raiz.letra[versos.suena] : null
                    // Cuánto tarda en cantar cada letra, según los versos de la misma canción
                    readonly property real porLetra: {
                        const l = ventana.raiz.letra, r = [];
                        for (let i = 0; i + 1 < l.length; i++) {
                            const va = l[i + 1].t - l[i].t;
                            if (l[i].texto.length > 5 && va > 0.5 && va < 8) r.push(va / l[i].texto.length);
                        }
                        return r.length < 4 ? 0.13 : Math.max(0.045, Math.min(0.22, r.sort((a, b) => a - b)[Math.floor(r.length * 0.4)]));
                    }
                    readonly property real lleva: {
                        if (!cantado?.texto) return -1;
                        const sigue = ventana.raiz.letra[versos.suena + 1]?.t ?? cantado.t + 5;
                        const v = (ventana.raiz.segundo + 0.25 - cantado.t) / Math.min((sigue - cantado.t) * 0.92, 0.5 + cantado.texto.length * porLetra);
                        return v > 1.15 ? -1 : Math.max(0, Math.min(1, v));
                    }
                    // Sin voz, tres golpes antes de entrar: 1, 2 y 3
                    readonly property int cuenta: {
                        const sigue = ventana.raiz.letra[versos.suena + 1]?.t;
                        if (!cantado || cantado.texto || sigue === undefined) return 0;
                        return Math.max(0, 3 - Math.floor((sigue - ventana.raiz.segundo) / ventana.raiz.fiesta.compas));
                    }
                    readonly property int lineas: verso?.lineCount ?? 1
                    pua: lleva < 0 ? -1 : lleva >= 1 ? 1 : lleva * lineas % 1
                    anchoPua: verso?.contentWidth ?? 0
                    readonly property int palabra: lleva < 0 ? -1 : cantado.texto.slice(0, Math.ceil(lleva * cantado.texto.length)).split(" ").length
                    onPalabraChanged: if (palabra > 1) toque()
                    barras: visible ? ventana.raiz.fiesta.barras : []
                    colores: ventana.raiz.fiesta.colores
                    opacity: vMedia.conLetra && !versos.sincronizada ? 0.3 : 1 // ahí pasan por encima de la letra
                    Connections {
                        target: ventana.raiz.fiesta
                        function onPunteo(fuerza: real, tono: real) { if (cuerdas.visible) cuerdas.puntear(fuerza, tono); }
                        function onEntranTodos() { if (cuerdas.visible) { cuerdas.rasgar(); chispas.estallar(vMedia.width * Math.random(), vMedia.height, 2); } }
                        function onJalon(fuerza: real, tono: real) { if (tololoche.visible) tololoche.jalar(fuerza, tono); }
                    }
                }
                Rectangle { // cada jalón alumbra desde el suelo
                    visible: ventana.baile.hondo > 0
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 170 + 200 * ventana.muro; opacity: Math.max(0.55 * ventana.hondo, 0.6 * ventana.muro)
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: tololoche.color }
                    }
                }
                Filo {
                    id: electrica
                    readonly property bool toca: ventana.fiesta && ventana.baile.cuerdas
                    anchors { left: parent.left; right: parent.right }
                    y: vMedia.conLetra ? cuerdas.centro + (cuerdas.verso?.height ?? 37) / 2 + 12 : cuerdas.centro - 60 // sin tachar el verso que suena
                    height: vMedia.height - y - 14
                    fuerza: toca ? ventana.raiz.fiesta.filo : 0
                    color: ventana.raiz.fiesta.colores[1] ?? ventana.raiz.fiesta.color
                    Connections {
                        target: ventana.raiz.fiesta
                        function onCanta(nota: real) { if (electrica.toca) electrica.seguir(nota); }
                    }
                }
                Timer { running: ventana.muro > 0.4; interval: 180; repeat: true; onTriggered: chispas.estallar(vMedia.width * Math.random(), vMedia.height * (0.5 + 0.5 * Math.random()), 1) }
                Impetu { // de los animes
                    id: impetu
                    visible: ventana.baile.impetu
                    anchors.fill: parent
                    centro: cuerdas.centro; colores: ventana.raiz.fiesta.colores
                }
                Tololoche {
                    id: tololoche
                    visible: ventana.baile.cuerdas
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 10 }
                    height: 66
                    color: ventana.raiz.fiesta.colores[0]; otro: "white"
                }
                Row { // los graves en el centro y los agudos hacia los lados
                    visible: !ventana.baile.cuerdas
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                    spacing: 3
                    Repeater {
                        model: 55
                        Rectangle {
                            required property int index
                            readonly property int lejos: Math.abs(index - 27)
                            anchors.bottom: parent.bottom
                            width: 7; radius: 3.5
                            height: 8 + 250 * ventana.baile.barra * Math.pow(ventana.raiz.fiesta.barras[Math.min(lejos, 23)] ?? 0, 1.5) * (0.5 + 0.5 * ventana.raiz.fiesta.fuerza) * (1 - lejos / 40)
                            readonly property var gama: ventana.raiz.fiesta.colores
                            color: ventana.baile.arcoiris ? gama[(Math.floor(lejos / 4) + ventana.raiz.fiesta.golpes) % gama.length] : ventana.raiz.fiesta.color
                            opacity: (vMedia.conLetra ? 0.30 : 0.65) - lejos * 0.006 // sin letra que tapar, más vivas
                        }
                    }
                }
                Rectangle { // la luz del ánimo
                    id: ambiente
                    readonly property var luz: ventana.raiz.fiesta.luz
                    readonly property color tinte: ventana.raiz.fiesta.velo
                    anchors.fill: parent
                    visible: ventana.raiz.animo !== ""
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(ambiente.tinte, ambiente.luz[0]) }
                        GradientStop { position: 0.5; color: Qt.alpha(ambiente.tinte, 0) }
                        GradientStop { position: 1; color: Qt.alpha(ambiente.tinte, ambiente.luz[1] + ambiente.luz[2] * ventana.pulso) }
                    }
                }
                Repeater { // un anillo por golpe, desde la carátula
                    model: 3
                    Ondulado {
                        id: anillo
                        required property int index
                        x: 18 + 58 - width / 2; y: 18 + 58 - height / 2
                        width: 116; height: 116; onda: ventana.baile.onda; crestas: ventana.baile.crestas; forma: ventana.baile.forma; radio: 116 * ventana.baile.radio
                        color: ventana.raiz.fiesta.color
                        opacity: 0
                        Connections {
                            target: ventana.raiz.fiesta
                            function onGolpesChanged() { if (ventana.fiesta && ventana.raiz.fiesta.golpes % 3 === anillo.index) crece.restart(); }
                        }
                        ParallelAnimation {
                            id: crece
                            NumberAnimation { target: anillo; property: "scale"; from: 0.9; to: 2.6; duration: 750; easing.type: Easing.OutCubic }
                            NumberAnimation { target: anillo; property: "opacity"; from: ventana.baile.anillo; to: 0; duration: 750 }
                        }
                    }
                }
                Chispas {
                    id: chispas
                    color: ventana.raiz.fiesta.color
                    colores: ventana.baile.pieza || ventana.baile.arcoiris ? ventana.raiz.fiesta.colores : []
                    pieza: ventana.baile.pieza; puerros: ventana.raiz.genero === "Vocaloid"; viento: ventana.baile.viento
                    readonly property bool sube: pieza === "humo" // desde abajo
                    readonly property bool caen: ["confeti", "lluvia", "petalo", "sakura"].includes(pieza) // de arriba
                    vida: ventana.baile.vida; rapidez: ventana.baile.rapidez; peso: ventana.baile.peso
                    anchors.fill: parent
                    activa: ventana.panel === "media"
                    Connections {
                        target: ventana.raiz.fiesta
                        function onGolpesChanged() { if (!ventana.fiesta || !ventana.baile.chispas) return;
                            const n = 3 + ventana.baile.chispas * ventana.raiz.fiesta.pulso;
                            if (chispas.sube) for (let i = 0; i < n * 0.25; i++) chispas.estallar(vMedia.width * Math.random(), vMedia.height, 1);
                            else if (!chispas.caen) chispas.estallar(76, 76, n);
                            else for (let i = 0; i < n * (["petalo", "sakura"].includes(chispas.pieza) ? 0.4 : 1.5); i++) chispas.estallar(vMedia.width * Math.random(), 4, 1);
                        }
                        function onEmpieza() { // el estribillo entra a lo grande
                            if (ventana.panel !== "media") return;
                            if (impetu.visible) impetu.barrer();
                            if (!ventana.baile.chispas) return;
                            const n = 8 + ventana.baile.chispas * 1.6;
                            if (chispas.caen || chispas.sube) for (let i = 0; i < n * 2; i++) chispas.estallar(vMedia.width * Math.random(), chispas.sube ? vMedia.height * (0.6 + 0.4 * Math.random()) : 4, 1);
                            else for (const x of [0.15, 0.5, 0.85]) chispas.estallar(vMedia.width * x, vMedia.height * 0.7, n);
                        }
                    }
                }
                Chispas { // lo que pone el ánimo, además de lo del estilo
                    id: aire
                    readonly property var es: ventana.raiz.fiesta.aire
                    anchors.fill: parent
                    activa: ventana.panel === "media" && !!es
                    pieza: es?.pieza ?? ""; colores: ventana.raiz.fiesta.colores; abre: es?.cada ? 180 : 16
                    rapidez: es?.rapidez ?? 0; peso: es?.peso ?? 0; vida: es?.vida ?? 1000
                    function soltar(n) { for (let i = 0; i < n; i++) estallar(vMedia.width * Math.random(), peso < 0 ? vMedia.height : -14, 1); }
                    Timer { interval: aire.es?.cada || 1000; repeat: true; running: ventana.fiesta && !!aire.es?.cada && !!vMedia.p?.isPlaying; onTriggered: aire.soltar(1) }
                    Connections {
                        target: ventana.raiz.fiesta
                        enabled: ventana.fiesta && !!aire.es
                        function onEmpieza() { aire.soltar(aire.es.cada ? 12 : 0); }
                        function onGolpesChanged() { // la euforia sale a chorros de las dos esquinas
                            if (!aire.es.cada) for (const x of [0.04, 0.96]) aire.estallar(vMedia.width * x, vMedia.height, 5 + 12 * ventana.raiz.fiesta.pulso);
                        }
                    }
                }
            }
            Shape { // luz de vela tras la carátula; no llega a las esquinas de la tarjeta
                id: vela
                visible: ventana.baile.vela
                x: 76 - width / 2; y: 76 - height / 2; width: 184; height: 184
                ShapePath {
                    strokeWidth: 0; strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: 92; centerY: 92; centerRadius: 92; focalX: 92; focalY: 92
                        GradientStop { position: 0.55; color: Qt.alpha("#ffb35c", 0.75) }
                        GradientStop { position: 1; color: Qt.alpha("#ffb35c", 0) }
                    }
                    PathAngleArc { centerX: 92; centerY: 92; radiusX: 92; radiusY: 92; sweepAngle: 360 }
                }
                SequentialAnimation on opacity { // parpadeo lento e irregular
                    loops: Animation.Infinite; running: vMedia.abierta && vela.visible
                    NumberAnimation { to: 0.9; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.6; duration: 500; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.8; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.5; duration: 1300; easing.type: Easing.InOutSine }
                }
            }
            ColumnLayout {
                id: cuerpo
                transform: Translate { x: (ventana.raiz.fiesta.golpes % 2 ? 1 : -1) * ventana.baile.tiembla * ventana.pulso; y: 9 * ventana.hondo }
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
                spacing: 12
                RowLayout {
                    spacing: 18
                    Ondulado { // el marco, y dentro la carátula con la misma forma
                        id: marco
                        Repeater { // cada jalón del bajo la desdobla en los colores del disco
                            model: ventana.baile.eco ? 3 : 0
                            Rectangle {
                                required property int index
                                z: -1 - index
                                width: 116; height: 116; radius: marco.radio
                                x: [1, -1, 0.4][index] * (14 + 5 * index) * Math.max(ventana.hondo, 0.5 * ventana.muro); y: [0.5, -0.4, 1][index] * (12 + 5 * index) * Math.max(ventana.hondo, 0.5 * ventana.muro)
                                color: "transparent"
                                border { width: 3; color: Qt.alpha(ventana.raiz.fiesta.colores[(index + 1) % ventana.raiz.fiesta.colores.length], 0.9 - 0.25 * index) }
                                opacity: Math.min(1, 3 * Math.max(ventana.hondo, 0.5 * ventana.muro))
                            }
                        }
                        property real vaiven: 0 // se mece, de -1 a 1
                        SequentialAnimation on vaiven {
                            loops: Animation.Infinite
                            running: vMedia.abierta && ventana.baile.mece > 0
                            paused: running && !vMedia.p?.isPlaying
                            NumberAnimation { to: 1; duration: 1700; easing.type: Easing.InOutSine }
                            NumberAnimation { to: -1; duration: 1700; easing.type: Easing.InOutSine }
                        }
                        implicitWidth: 116; implicitHeight: 116
                        onda: ventana.baile.onda; crestas: ventana.baile.crestas; forma: ventana.baile.forma; radio: 116 * ventana.baile.radio
                        scale: ventana.fiesta ? 0.9 + 0.1 * Math.min(1, ventana.raiz.audio?.volume ?? 0) : 1 // crece con el volumen
                        transform: [
                            Translate { x: 9 * ventana.cadera; y: 12 * ventana.agacha },
                            Scale { origin { x: 58; y: 58 } xScale: 1 + ventana.baile.late * Math.max(ventana.pulso, 1.3 * ventana.hondo); yScale: xScale },
                            Rotation { origin { x: 58; y: 58 } angle: (ventana.raiz.fiesta.golpes % 2 ? 1 : -1) * ventana.baile.gira * ventana.pulso + ventana.baile.mece * marco.vaiven + (ventana.fiesta ? ventana.baile.ladea : 0) + 7 * ventana.cadera }
                        ]
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        color: ventana.fiesta ? ventana.raiz.fiesta.color : ventana.tono
                        Item {
                            id: disco
                            anchors { fill: parent; margins: 5 }
                            layer.enabled: true
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: molde; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                            Rectangle { anchors.fill: parent; color: ventana.alto }
                            Text { anchors.centerIn: parent; text: "󰝚"; color: ventana.raiz.tema.suave; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 40 } }
                            Image { anchors.fill: parent; source: vMedia.p?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize { width: 212; height: 212 } }
                            Repeater { // los surcos y el agujero de un vinilo
                                model: ventana.baile.vinilo ? 5 : 0
                                Rectangle {
                                    required property int index
                                    anchors.centerIn: parent
                                    width: [102, 86, 70, 54, 14][index]; height: width; radius: width / 2
                                    color: index === 4 ? ventana.fondo : "transparent"
                                    border { width: index === 4 ? 2 : 1; color: Qt.alpha("black", index === 4 ? 0.6 : 0.35) }
                                }
                            }
                        }
                        NumberAnimation { // gira mientras suena, y se queda donde estaba al pausar
                            id: vuelta
                            target: disco; property: "rotation"; from: 0; to: 360; duration: 9000; loops: Animation.Infinite
                            running: vMedia.abierta && ventana.baile.vinilo
                            paused: running && !vMedia.p?.isPlaying
                            onStopped: disco.rotation = 0
                        }
                        TapHandler { cursorShape: Qt.PointingHandCursor; onTapped: ventana.raiz.sigue = !ventana.raiz.sigue } // la fiesta, a mano
                        Ondulado { id: molde; anchors { fill: parent; margins: 5 } onda: ventana.baile.onda; crestas: ventana.baile.crestas; forma: ventana.baile.forma; radio: 106 * ventana.baile.radio; color: "white"; layer.enabled: true; visible: false }
                    }
                    ColumnLayout {
                        spacing: 2
                        Letra { Layout.fillWidth: true; text: vMedia.p?.trackTitle ?? ""; font { pixelSize: 17; weight: Font.Bold } }
                        RowLayout {
                            spacing: 8
                            Letra { Layout.fillWidth: true; Layout.maximumWidth: implicitWidth + 1; text: vMedia.p?.trackArtist ?? ""; color: ventana.raiz.tema.suave }
                            Ficha { // el género; si no se sabe, lo pregunta
                                readonly property var estilo: ventana.raiz.fiesta.estilos[ventana.raiz.estilo]
                                readonly property var animo: ventana.raiz.fiesta.animos[ventana.raiz.animo]
                                visible: ventana.raiz.generoDe === ventana.raiz.cancion || !!estilo || !!animo
                                implicitHeight: 24
                                icono: estilo?.icono ?? animo?.icono ?? "󰝚"
                                texto: [ventana.raiz.estilo !== "lofi" && ventana.raiz.genero || estilo?.nombre, animo?.nombre].filter(x => x).join(" · ") || "¿Qué estilo es?"
                                activa: vMedia.eligiendo || (!estilo && !animo)
                                onPulsada: vMedia.eligiendo = !vMedia.eligiendo
                            }
                            Ficha { // lo que parece por la letra; no se aplica solo
                                visible: ventana.raiz.pareceTriste && !vMedia.eligiendo
                                implicitHeight: 24
                                icono: ventana.raiz.fiesta.animos.melancolia.icono; texto: "¿Triste?"
                                onPulsada: ventana.raiz.elegirBaile(ventana.raiz.genero ? "" : ventana.raiz.estilo, "melancolia")
                            }
                            Item { Layout.fillWidth: true }
                        }
                        RowLayout {
                            Layout.topMargin: 10
                            spacing: 8
                            Boton { glifo: "󰒮"; onda: 2.5; baile: ventana.baile; enabled: !!vMedia.p?.canGoPrevious; onPulsado: vMedia.p.previous() }
                            Boton { glifo: vMedia.p?.isPlaying ? "󰏤" : "󰐊"; principal: true; baile: ventana.baile; implicitWidth: 84; implicitHeight: 48; onda: vMedia.p?.isPlaying ? 4 : 0; onPulsado: vMedia.p.togglePlaying() }
                            Boton { glifo: "󰒭"; onda: 2.5; baile: ventana.baile; enabled: !!vMedia.p?.canGoNext; onPulsado: vMedia.p.next() }
                        }
                    }
                }
                RowLayout {
                    spacing: 10
                    Tiempo { text: (vMedia.ciega ? "~" : "") + vMedia.minutos(vMedia.dura > 0 ? progreso.visto * vMedia.dura : ventana.raiz.segundo); Layout.preferredWidth: 42 }
                    Onda {
                        id: progreso
                        Layout.fillWidth: true
                        valor: vMedia.dura > 0 ? Math.max(0, Math.min(1, ventana.raiz.segundo / vMedia.dura)) : 1
                        viva: !!vMedia.p?.isPlaying
                        movible: vMedia.movible
                        tono: ventana.tono
                        resto: ventana.alto
                        onBuscado: v => vMedia.ir(v * vMedia.dura)
                    }
                    Tiempo { text: vMedia.dura > 0 ? vMedia.minutos(vMedia.dura) : "–:––"; Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight }
                }
                Repeater { // lo que elijas queda para esta canción; otro clic lo quita
                    model: [{ titulo: "Estilo", lista: ventana.raiz.fiesta.estilos, actual: ventana.raiz.estilo }, { titulo: "Ánimo", lista: ventana.raiz.fiesta.animos, actual: ventana.raiz.animo }]
                    Flow {
                        id: grupo
                        required property int index
                        required property var modelData
                        visible: vMedia.eligiendo
                        Layout.fillWidth: true
                        spacing: 6
                        Letra { text: grupo.modelData.titulo; color: ventana.raiz.tema.suave; font.pixelSize: 13; height: 30; width: 46; verticalAlignment: Text.AlignVCenter }
                        Repeater {
                            model: Object.keys(grupo.modelData.lista)
                            Ficha {
                                required property string modelData
                                icono: grupo.modelData.lista[modelData].icono
                                texto: grupo.modelData.lista[modelData].nombre
                                activa: grupo.modelData.actual === modelData
                                onPulsada: {
                                    const nuevo = activa ? "" : modelData, r = ventana.raiz;
                                    // El del catálogo no se guarda como si lo hubieras elegido tú
                                    if (grupo.index === 0) r.elegirBaile(nuevo, r.animo); else r.elegirBaile(r.genero ? "" : r.estilo, nuevo);
                                }
                            }
                        }
                    }
                }
                Item { visible: !vMedia.conLetra && ventana.fiesta; implicitHeight: 110 } // aquí se ven las frecuencias
                RowLayout {
                    visible: !vMedia.conLetra && !ventana.fiesta
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    Dibujo { nombre: "fantasma-dormido"; sourceSize { width: 20; height: 20 } }
                    Letra { text: ventana.raiz.buscandoLetra ? "Buscando la letra…" : "Sin letra para esta canción"; color: ventana.raiz.tema.suave; font.pixelSize: 13 }
                }
                Letra {
                    visible: vMedia.ciega && versos.sincronizada
                    Layout.fillWidth: true
                    text: "¿Va corrida? Toca el verso que suena"
                    horizontalAlignment: Text.AlignHCenter
                    color: ventana.raiz.tema.suave; font.pixelSize: 12
                }
                ListView {
                    id: versos
                    visible: vMedia.conLetra
                    Layout.fillWidth: true
                    implicitHeight: !ventana.fiesta ? 156 : ventana.baile.cuerdas ? 258 : 236
                    topMargin: sincronizada ? height / 2 - 16 : 30; bottomMargin: topMargin // el primero y el último también se centran
                    clip: true
                    spacing: !ventana.fiesta ? 10 : ventana.baile.cuerdas ? 14 : 6 // con sitio para la cuerda y la púa
                    readonly property bool sincronizada: ventana.raiz.sincronizada
                    readonly property int suena: ventana.raiz.suena
                    model: vMedia.visible ? ventana.raiz.letra : []
                    highlightFollowsCurrentItem: false
                    currentIndex: suena
                    // Los versos miden distinto: se calcula dónde queda centrado el que suena y se va hasta ahí
                    function centrar(suave) {
                        const antes = contentY;
                        desliza.stop();
                        if (suena < 0) positionViewAtBeginning(); else positionViewAtIndex(suena, ListView.Center);
                        if (!suave || contentY === antes) return;
                        desliza.to = contentY;
                        contentY = antes;
                        desliza.start();
                    }
                    NumberAnimation { id: desliza; target: versos; property: "contentY"; duration: 380; easing.type: Easing.OutCubic }
                    function acomodar() { forceLayout(); centrar(false); }
                    onSuenaChanged: { centrar(true); if (cuerdas.visible) cuerdas.rasgar(); }
                    onMovementStarted: desliza.stop()
                    onModelChanged: Qt.callLater(acomodar)
                    onHeightChanged: Qt.callLater(acomodar) // al llegar la letra aún mide 0
                    delegate: Letra {
                        id: verso
                        required property int index
                        required property var modelData
                        readonly property bool ahora: index === versos.suena
                        width: vMedia.implicitWidth - 36 // la lista mide 0 hasta que se muestra
                        // Como en los subtítulos de un opening: lo cantado se va pintando
                        readonly property bool karaoke: ahora && ventana.fiesta && ventana.baile.karaoke
                        readonly property int cantadas: karaoke && cuerdas.lleva >= 0 ? Math.ceil(cuerdas.lleva * modelData.texto.length) : 9999
                        function limpio(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;"); }
                        text: karaoke && modelData.texto ? limpio(modelData.texto.slice(0, cantadas)) + `<font color="#ffffff">${limpio(modelData.texto.slice(cantadas))}</font>` : modelData.texto || "•  •  •" // un trozo sin voz
                        readonly property bool sueltas: ahora && ventana.fiesta && ventana.baile.palabras && versos.sincronizada
                        Loader { // palabra por palabra
                            active: verso.sueltas; anchors.fill: parent
                            sourceComponent: Cantada {
                                texto: verso.modelData.texto || "•  •  •"; letra: verso.font; margen: verso.leftPadding
                                salta: ventana.baile.salta; sobria: ventana.baile.rimas; rimas: ventana.baile.rimas ? Rimas.delVerso(ventana.raiz.letra.map(l => l.texto), verso.index) : []
                                paso: Math.max(90, Math.min(170, 3000 * cuerdas.porLetra)); empuje: ventana.raiz.fiesta.bajo
                                cantadas: !verso.modelData.texto ? Math.max(0, 3 * cuerdas.cuenta - 2) : cuerdas.lleva >= 0 ? Math.ceil(cuerdas.lleva * texto.length) : 9999
                                color: sobria ? "white" : ventana.tono; otro: sobria ? ventana.raiz.fiesta.delDisco[0] : ventana.raiz.fiesta.colores[1] ?? color; oscuro: ventana.fondo
                            }
                        }
                        textFormat: karaoke ? Text.StyledText : Text.PlainText
                        style: karaoke ? Text.Outline : Text.Normal; styleColor: ventana.fondo
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        leftPadding: ventana.perreo ? 50 : ventana.fiesta ? 32 : 0; rightPadding: leftPadding // para crecer con cada golpe sin cortarse
                        font { pixelSize: ventana.fiesta ? 27 : 17; weight: ahora ? Font.Black : Font.DemiBold }
                        Rectangle { // un fondo liso lo separa de la fiesta y de los demás
                            z: -1
                            anchors.centerIn: parent
                            width: verso.contentWidth + 40; height: parent.height + 6; radius: 18
                            color: Qt.alpha(ventana.fondo, 0.82)
                            border { width: ventana.baile.rimas ? 0 : 2; color: Qt.alpha(ventana.raiz.fiesta.color, 0.35 + 0.65 * ventana.pulso) }
                            opacity: verso.ahora && ventana.fiesta && !ventana.baile.cuerdas && !ventana.baile.karaoke ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                        }
                        color: sueltas ? "transparent" : !ahora ? ventana.raiz.tema.texto : ventana.tono
                        readonly property bool cabe: y + height * 0.18 >= versos.contentY && y + height * 0.82 <= versos.contentY + versos.height
                        opacity: ahora || !versos.sincronizada ? 1 : ventana.fiesta && !cabe ? 0 : (index < versos.suena ? 0.25 : 0.42) + (ventana.fiesta ? 0.2 : 0) // con fiesta detrás, más claros
                        scale: ahora ? 1 : ventana.fiesta ? 0.64 : 0.86
                        transform: [
                            Scale { origin { x: verso.width / 2; y: verso.height / 2 } xScale: 1 + (verso.ahora ? ventana.baile.verso : 0) * Math.max(ventana.pulso, 1.2 * ventana.hondo, 1.3 * ventana.muro); yScale: xScale },
                            Translate { x: verso.ahora ? 10 * ventana.cadera : 0; y: verso.ahora ? 6 * ventana.agacha : 0 }
                        ]
                        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 320 } }
                        Behavior on color { enabled: !ventana.baile.palabras; ColorAnimation { duration: 320 } }
                        TapHandler { enabled: versos.sincronizada && vMedia.movible; onTapped: vMedia.ir(verso.modelData.t) }
                    }
                    // Se desvanece arriba y abajo
                    Velo { parent: versos; arriba: true }
                    Velo { parent: versos; anchors.bottom: parent.bottom }
                }
            }
        }

        // --- volumen y brillo ---
        Cara {
            id: vControles
            property int fila: -1 // la elegida con las flechas
            onVisibleAhoraChanged: if (visibleAhora) fila = -1
            // Volumen y brillo se mueven con ←→; las demás filas eligen con ←→ y aplican con Enter
            readonly property var filas: [filaInterruptores, filaAgentes, filaVolumen, filaSalidas]
                .concat(Array.from({ length: filasBrillo.count }, (_, i) => filasBrillo.itemAt(i)), [filaEnergia, filaFondos])
                .filter(f => f?.visible)
            function tecla(e) {
                const lado = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1 }[e.key];
                const salto = { [Qt.Key_Up]: -1, [Qt.Key_Backtab]: -1, [Qt.Key_Down]: 1, [Qt.Key_Tab]: 1 }[e.key];
                const entrar = [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(e.key);
                if (!lado && !salto && !entrar) return;
                e.accepted = true;
                if (salto || fila < 0) fila = Math.max(0, Math.min(filas.length - 1, fila + (salto ?? 1)));
                const f = filas[fila];
                if (entrar) f?.entrar?.();
                else if (lado && f?.mover) f.mover(lado);
                else if (lado) f?.movido(Math.max(0, Math.min(1, f.valor + lado * (e.modifiers & Qt.ShiftModifier ? 0.1 : 0.01))));
            }
            readonly property var elegida: filas[fila] ?? null
            implicitWidth: 440
            implicitHeight: columna.implicitHeight + 40
            Column {
                id: columna
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 22; rightMargin: 22 }
                spacing: 16
                Interruptores { id: filaInterruptores; raiz: ventana.raiz; width: parent.width; elegida: vControles.elegida === this }
                BotonAgentes { id: filaAgentes; raiz: ventana.raiz; width: parent.width; elegida: vControles.elegida === this }
                NivelVolumen { id: filaVolumen; width: parent.width; elegido: vControles.elegida === this }
                Opciones { // por dónde suena
                    id: filaSalidas
                    raiz: ventana.raiz
                    width: parent.width
                    visible: ventana.raiz.salidas.length > 1
                    elegida: vControles.elegida === this
                    opciones: ventana.raiz.salidas.map(s => ({ clave: s.name, texto: s.nickname || s.description || s.name }))
                    actual: ventana.raiz.salida?.name ?? ""
                    onElegido: clave => ventana.raiz.ponerSalida(clave)
                }
                Repeater {
                    id: filasBrillo
                    model: ventana.raiz.brillos
                    NivelBrillo {
                        required property int index
                        required property var model
                        width: columna.width
                        pantalla: model.pantalla; valor: model.valor
                        elegido: vControles.elegida === this
                    }
                }
                Opciones {
                    id: filaEnergia
                    raiz: ventana.raiz
                    width: parent.width
                    visible: opciones.length > 1
                    elegida: vControles.elegida === this
                    readonly property var nombres: ({ "power-saver": "Ahorro", balanced: "Equilibrado", performance: "Rendimiento" })
                    opciones: (ventana.raiz.ajustes.perfiles ?? []).map(p => ({ clave: p, texto: nombres[p] ?? p }))
                    actual: ventana.raiz.ajustes.energia ?? ""
                    onElegido: clave => ventana.raiz.ajustar(["energia", clave])
                }
                Fondos { id: filaFondos; raiz: ventana.raiz; abierto: vControles.visibleAhora; width: parent.width; elegida: vControles.elegida === this }
            }
        }

        // --- lo que acaba de cambiar con las teclas ---
        Cara {
            id: vNivel
            property string cual: "volumen" // se queda mientras se desvanece
            readonly property string nuevo: ventana.raiz.nivel
            onNuevoChanged: if (nuevo) cual = nuevo
            implicitWidth: 380
            implicitHeight: 82
            NivelVolumen { visible: vNivel.cual === "volumen"; anchors { fill: parent; margins: 14; leftMargin: 20; rightMargin: 20 } }
            Repeater {
                model: ventana.raiz.brillos
                NivelBrillo {
                    required property var model
                    visible: vNivel.cual === model.pantalla
                    anchors { fill: parent; margins: 14; leftMargin: 20; rightMargin: 20 }
                    pantalla: model.pantalla; valor: model.valor
                }
            }
            HoverHandler { onHoveredChanged: ventana.raiz.sostener(hovered) } // para arrastrar sin prisa
        }

        // --- agentes ---
        Cara {
            id: vAgentes
            implicitWidth: 500
            implicitHeight: panelAgentes.implicitHeight + 36
            PanelAgentes { id: panelAgentes; raiz: ventana.raiz; visto: vAgentes.visibleAhora; onListo: isla.forceActiveFocus(); anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 } }
        }

        // --- historial ---
        Cara {
            id: vHistorial
            implicitWidth: 460
            implicitHeight: Math.min(470, 74 + (ventana.raiz.historial.length ? Math.max(44, lista.contentHeight) : 92))
            RowLayout {
                id: cabecera
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14; leftMargin: 22 }
                Letra { Layout.fillWidth: true; text: "Notificaciones"; font { pixelSize: 17; weight: Font.Bold } }
                Boton { implicitWidth: 44; implicitHeight: 34; glifo: ventana.raiz.silencio ? "󰂛" : "󰂚"; principal: ventana.raiz.silencio; onPulsado: ventana.raiz.silencio = !ventana.raiz.silencio }
                Boton { implicitWidth: 44; implicitHeight: 34; glifo: "󰎟"; enabled: ventana.raiz.historial.length > 0; onPulsado: ventana.raiz.historial = [] }
            }
            Column {
                visible: ventana.raiz.historial.length === 0
                anchors { horizontalCenter: parent.horizontalCenter; top: cabecera.bottom; topMargin: 10 }
                spacing: 8
                Dibujo { nombre: "fantasma-dormido"; anchors.horizontalCenter: parent.horizontalCenter; sourceSize { width: 44; height: 44 } }
                Letra { text: "Nada por aquí"; color: ventana.raiz.tema.suave }
            }
            ListView {
                id: lista
                anchors { left: parent.left; right: parent.right; top: cabecera.bottom; bottom: parent.bottom; margins: 12; topMargin: 10; bottomMargin: 14 }
                clip: true
                spacing: 4
                model: vHistorial.visible ? ventana.raiz.historial : []
                delegate: Item {
                    id: fila
                    required property var modelData
                    width: lista.width
                    height: Math.max(52, textos.implicitHeight + 14)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 12
                        Image { visible: fila.modelData.icono !== ""; source: fila.modelData.icono; sourceSize { width: 32; height: 32 } Layout.preferredWidth: 32; Layout.preferredHeight: 32; fillMode: Image.PreserveAspectFit }
                        ColumnLayout {
                            id: textos
                            spacing: 0
                            Letra { Layout.fillWidth: true; text: fila.modelData.titulo; font.pixelSize: 14 }
                            Letra { Layout.fillWidth: true; visible: text !== ""; text: fila.modelData.texto.replace(/<[^>]*>/g, "").replace(/\s+/g, " "); color: ventana.raiz.tema.suave; font.pixelSize: 13 }
                        }
                        Letra { text: Qt.formatTime(fila.modelData.hora, "HH:mm"); color: ventana.raiz.tema.suave; font.pixelSize: 12 }
                    }
                }
            }
        }
    }
}
