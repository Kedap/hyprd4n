// Los agentes de tmux: quién espera, en qué proyecto y rama, y sus últimas líneas. Abajo, los
// escritorios ocultos de hyprghost. Los datos los pide isla.qml a bin/agentes.sh.
import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: panel
    required property var raiz
    property bool visto: false     // en este monitor
    signal listo                   // terminó de escribir: el teclado vuelve a la isla
    readonly property var tema: raiz.tema
    spacing: 10

    component Letra: Text {
        color: panel.tema.texto
        font { family: "Google Sans Flex"; pixelSize: 14; weight: Font.Medium }
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    readonly property var estados: ({
        blocked: { dibujo: "asustado-1", texto: "espera", color: tema.lila },
        done: { dibujo: "cerezas", texto: "terminó", color: tema.acento },
        working: { dibujo: "pacman", texto: "trabaja", color: tema.mantequilla },
        idle: { dibujo: "fantasma-dormido", texto: "en pausa", color: tema.suave }
    })
    property real ahora: Date.now() / 1000
    Timer { interval: 1000; running: panel.raiz.conAgentes; repeat: true; triggeredOnStart: true; onTriggered: panel.ahora = Date.now() / 1000 }
    function hace(desde) {
        if (!desde) return "";
        const s = Math.max(0, Math.floor(ahora - desde));
        return s < 60 ? s + " s" : s < 3600 ? Math.floor(s / 60) + " min" : Math.floor(s / 3600) + " h";
    }
    function tecla(e) {
        if (raiz.escribiendo) { e.accepted = true; return; } // el campo deja pasar Enter y las flechas
        const l = raiz.agentes, i = l.findIndex(a => a.pane === raiz.elegido);
        const salto = { [Qt.Key_Up]: -1, [Qt.Key_Down]: 1 }[e.key];
        if (salto && l.length) raiz.elegido = l[Math.max(0, Math.min(l.length - 1, i + salto))].pane;
        else if (e.key === Qt.Key_R) raiz.escribir();
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && i >= 0) raiz.irAlAgente(raiz.elegido);
        else return;
        lista.positionViewAtIndex(Math.max(0, l.findIndex(a => a.pane === raiz.elegido)), ListView.Contain);
        e.accepted = true;
    }

    RowLayout {
        Layout.leftMargin: 6; Layout.rightMargin: 6
        Letra { Layout.fillWidth: true; text: "Agentes"; font { pixelSize: 17; weight: Font.Bold } }
        Letra {
            readonly property int n: panel.raiz.agentes.filter(a => a.estado === "blocked").length
            visible: n > 0
            text: n === 1 ? "1 espera" : n + " esperan"; color: panel.tema.lila
        }
    }

    ColumnLayout {
        visible: panel.raiz.agentes.length === 0
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: 8
        spacing: 8
        Image { Layout.alignment: Qt.AlignHCenter; source: "file://" + Quickshell.env("HOME") + "/.cache/hypr-shell/iconos/fantasma-dormido.svg"; sourceSize { width: 44; height: 44 } }
        Letra { text: "No hay agentes abiertos en tmux"; color: panel.tema.suave }
    }

    ListView {
        id: lista
        visible: panel.raiz.agentes.length > 0
        Layout.fillWidth: true
        implicitHeight: Math.min(panel.raiz.fantasmas.length ? 4 : 5, panel.raiz.agentes.length) * 54
        clip: true
        model: panel.raiz.agentes
        delegate: Item {
            id: fila
            required property var modelData
            readonly property var como: panel.estados[modelData.estado] ?? panel.estados.idle
            readonly property bool elegida: modelData.pane === panel.raiz.elegido
            width: lista.width; height: 54
            Rectangle { anchors { fill: parent; topMargin: 2; bottomMargin: 2 } radius: 18; color: panel.tema.alto; opacity: fila.elegida ? 0.75 : encima.hovered ? 0.35 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
            RowLayout {
                anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                spacing: 12
                Image { source: "file://" + Quickshell.env("HOME") + "/.cache/hypr-shell/iconos/" + fila.como.dibujo + ".svg"; sourceSize { width: 24; height: 24 } }
                ColumnLayout {
                    spacing: 0
                    RowLayout {
                        spacing: 8
                        Letra { text: fila.modelData.agente; font.weight: Font.Bold }
                        Letra { Layout.fillWidth: true; text: fila.modelData.proyecto + (fila.modelData.rama ? "  󰘬 " + fila.modelData.rama : ""); font.family: "CaskaydiaCove Nerd Font Propo"; font.pixelSize: 13 }
                    }
                    Letra { Layout.fillWidth: true; visible: text !== ""; text: fila.modelData.titulo; color: panel.tema.suave; font.pixelSize: 12 }
                }
                ColumnLayout {
                    spacing: 0
                    Letra { Layout.alignment: Qt.AlignRight; text: fila.como.texto; color: fila.como.color; font.pixelSize: 13 }
                    Letra { Layout.alignment: Qt.AlignRight; text: panel.hace(fila.modelData.desde); color: panel.tema.suave; font { pixelSize: 12; features: { "tnum": 1 } } }
                }
            }
            HoverHandler { id: encima; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered && !panel.raiz.escribiendo) panel.raiz.elegido = fila.modelData.pane }
            TapHandler { onTapped: panel.raiz.irAlAgente(fila.modelData.pane) }
        }
    }

    Rectangle { // las últimas líneas del elegido
        visible: panel.raiz.agentes.length > 0
        Layout.fillWidth: true
        implicitHeight: 172
        radius: 16
        color: panel.tema.superficie
        clip: true
        Text {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            text: panel.raiz.lineas || "…"
            textFormat: Text.PlainText
            color: panel.tema.suave
            font { family: "CaskaydiaCove Nerd Font Mono"; pixelSize: 10 }
        }
    }

    Rectangle { // responder sin ir a la terminal
        visible: panel.raiz.contestable
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 20
        color: panel.tema.alto
        border { width: panel.raiz.escribiendo ? 2 : 0; color: panel.raiz.problema ? panel.tema.lila : panel.tema.acento }
        Letra {
            anchors { left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 16; verticalCenter: parent.verticalCenter }
            visible: !panel.raiz.escribiendo || campo.text === ""
            text: panel.raiz.problema || (panel.raiz.escribiendo ? "Tu respuesta, o el número de la opción" : "R para responder · Enter para ir a la terminal")
            color: panel.tema.suave; font.pixelSize: 13
        }
        TextInput {
            id: campo
            anchors { left: parent.left; right: aviso.left; leftMargin: 16; rightMargin: 12; verticalCenter: parent.verticalCenter }
            visible: panel.raiz.escribiendo
            onVisibleChanged: { text = ""; if (visible && panel.visto) forceActiveFocus(); else if (!visible && panel.visto) panel.listo(); }
            onTextEdited: panel.raiz.problema = ""
            clip: true
            maximumLength: 2000
            color: panel.tema.texto; selectionColor: panel.tema.acento; selectedTextColor: panel.tema.sobreAcento
            font { family: "Google Sans Flex"; pixelSize: 14; weight: Font.Medium }
            onAccepted: panel.raiz.responder(text)
            Keys.onEscapePressed: panel.raiz.escribiendo = false
        }
        Letra {
            id: aviso
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            visible: panel.raiz.escribiendo && campo.text !== ""
            text: panel.raiz.problema || "Enter envía"
            width: Math.min(implicitWidth, 260)
            color: panel.raiz.problema ? panel.tema.lila : panel.tema.suave; font.pixelSize: 12
        }
        TapHandler { enabled: !panel.raiz.escribiendo; onTapped: panel.raiz.escribir() }
        HoverHandler { cursorShape: panel.raiz.escribiendo ? Qt.IBeamCursor : Qt.PointingHandCursor }
    }

    Row {
        visible: panel.raiz.fantasmas.length > 0
        Layout.leftMargin: 4
        spacing: 10
        Repeater {
            model: panel.raiz.fantasmas.slice(0, 3)
            Column {
                id: ghost
                required property var modelData
                spacing: 4
                Rectangle {
                    width: 146; height: 92; radius: 12; color: panel.tema.alto; clip: true
                    Image {
                        anchors { fill: parent; margins: 3 }
                        source: ghost.modelData.imagen ? "file://" + ghost.modelData.imagen + "?" + panel.raiz.vuelta : ""
                        cache: false; asynchronous: true; fillMode: Image.PreserveAspectFit; sourceSize.width: 292
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: panel.raiz.verFantasma(ghost.modelData.nombre) }
                }
                Letra { width: 146; text: ghost.modelData.nombre; horizontalAlignment: Text.AlignHCenter; color: panel.tema.suave; font.pixelSize: 12 }
            }
        }
    }
}
