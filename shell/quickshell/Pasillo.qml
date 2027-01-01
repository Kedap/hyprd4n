// Un nivel de 0 a 1 como pasillo de Pac-Man. Al subir, los fantasmas que esperan delante se asustan y
// se los come; al bajar, lo persiguen.
import QtQuick
import Quickshell

Item {
    id: pasillo
    property real valor: 0
    property bool apagado: false
    property bool activo: false
    property color tono
    property real pulso: 0
    signal movido(real v)
    signal comido(real x)

    implicitHeight: 32
    opacity: apagado ? 0.4 : 1
    readonly property string iconos: "file://" + Quickshell.env("HOME") + "/.cache/hypr-shell/iconos/"
    readonly property real cuerpo: height - 8
    readonly property real recorrido: width - height
    property bool sube: true
    property int comidos: 0
    property real anterior: 0
    onValorChanged: { if (valor !== anterior) sube = valor > anterior; anterior = valor; }
    onActivoChanged: if (activo) comidos = 0
    property real visto: valor
    Behavior on visto { enabled: !zona.pressed; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    component Figura: Image { width: pasillo.cuerpo; height: width; y: 4; sourceSize { width: 48; height: 48 } }

    Rectangle { anchors.fill: parent; radius: height / 2; color: "transparent"; border { width: 2; color: pasillo.tono } opacity: 0.6 + 0.4 * pasillo.pulso }
    Rectangle { anchors { fill: parent; margins: 4 } radius: height / 2; color: "transparent"; border { width: 1; color: pasillo.tono } opacity: 0.3 }
    Repeater {
        model: 20
        Rectangle {
            required property int index
            readonly property real lugar: (index + 1) / 20
            readonly property bool grande: index % 5 === 4
            width: grande ? 9 : 4; height: width; radius: width / 2
            x: pasillo.height / 2 + pasillo.recorrido * lugar - width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: "#fff0cc" // el de iconos/bolita.svg
            scale: 1 + 0.5 * pasillo.pulso
            visible: lugar > pasillo.visto + 0.02
        }
    }
    Repeater {
        model: 3
        Figura {
            id: fantasma
            required property int index
            readonly property real lugar: [0.34, 0.62, 0.88][index]
            readonly property bool delante: lugar > pasillo.visto
            property int paso: 0
            readonly property real detras: pac.x + (index + 1) * (width + 3) // persiguiéndolo
            x: pasillo.sube ? 4 + pasillo.recorrido * lugar : detras
            opacity: (pasillo.sube ? delante : detras < pasillo.width - width) ? 1 : 0
            Behavior on x { NumberAnimation { duration: 220 + 60 * fantasma.index } }
            Behavior on opacity { NumberAnimation { duration: 120 } }
            rotation: (index % 2 ? 1 : -1) * 12 * pasillo.pulso
            source: pasillo.iconos + (pasillo.sube ? "asustado-" + (1 + reloj.tic % 2) : "fantasma-" + (index + 1)) + ".svg"
            onDelanteChanged: {
                if (delante || !pasillo.sube || !pasillo.activo) return;
                premio.text = 200 * Math.pow(2, Math.min(3, pasillo.comidos++));
                premio.x = 4 + pasillo.recorrido * lugar - premio.width - 8; // donde Pac-Man ya pasó
                gana.restart();
                pasillo.comido(x + width / 2);
            }
        }
    }
    Timer { id: reloj; property int tic: 0; interval: 130; repeat: true; running: pasillo.activo; onTriggered: tic++ }
    Figura {
        id: pac
        x: 4 + pasillo.recorrido * pasillo.visto
        mirror: !pasillo.sube
        scale: 1 + 0.15 * pasillo.pulso
        source: pasillo.iconos + (reloj.tic % 2 ? "pacman-cerrado" : "pacman") + ".svg"
    }
    Text {
        id: premio
        anchors.verticalCenter: parent.verticalCenter
        opacity: 0
        color: "#8ff7ff"; style: Text.Outline; styleColor: "#101418"
        font { family: "Google Sans Flex"; pixelSize: 15; weight: Font.Black }
        NumberAnimation { id: gana; target: premio; property: "opacity"; from: 1; to: 0; duration: 900; easing.type: Easing.InQuad }
    }
    MouseArea {
        id: zona
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function llevar(x) { pasillo.movido(Math.max(0, Math.min(1, (x - pasillo.height / 2) / pasillo.recorrido))); }
        onPressed: e => llevar(e.x)
        onPositionChanged: e => { if (pressed) llevar(e.x); }
    }
    WheelHandler { // de 2 en 2
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => pasillo.movido(Math.max(0, Math.min(1, pasillo.valor + e.angleDelta.y / 120 * 0.02)))
    }
}
