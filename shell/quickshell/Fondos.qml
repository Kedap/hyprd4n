// Los fondos del día o de la noche. Al elegir uno cambian los colores de todo; el ciclo de
// comun/wallpaper.fish sigue y a las tres horas pone otro.
import QtQuick

ListView {
    id: tira
    required property var raiz
    property bool elegida: false
    property bool abierto: false   // en este monitor
    readonly property var fondos: raiz.ajustes.fondos ?? []
    visible: fondos.length > 0
    height: 74
    orientation: ListView.Horizontal
    spacing: 8
    clip: true
    // Las miniaturas se cargan al asomarse, y se sueltan al cerrar el panel
    model: abierto ? fondos.length : 0
    cacheBuffer: 0
    property int cual: 0
    onElegidaChanged: if (elegida) { cual = Math.max(0, fondos.indexOf(raiz.ajustes.fondo)); positionViewAtIndex(cual, ListView.Center); }
    function mover(lado) { cual = Math.max(0, Math.min(fondos.length - 1, cual + lado)); positionViewAtIndex(cual, ListView.Contain); }
    function entrar() { if (fondos[cual]) raiz.ajustar(["fondo", fondos[cual]]); }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad // en Wayland, Qt llama TouchPad a cualquier rueda
        onWheel: e => tira.contentX = Math.max(0, Math.min(tira.contentWidth - tira.width, tira.contentX - (e.angleDelta.y || e.angleDelta.x)))
    }

    delegate: Rectangle {
        id: ficha
        required property int index
        readonly property string ruta: tira.fondos[index] ?? ""
        width: 118; height: 74; radius: 14
        color: tira.raiz.tema.alto
        border {
            width: ruta === tira.raiz.ajustes.fondo || (tira.elegida && tira.cual === index) ? 3 : 0
            color: tira.elegida && tira.cual === index ? tira.raiz.tema.texto : tira.raiz.tema.acento
        }
        opacity: tira.raiz.cambiando === ruta ? 0.5 : 1
        Image {
            anchors { fill: parent; margins: 4 }
            source: ficha.ruta ? "file://" + ficha.ruta.split("/").map(encodeURIComponent).join("/") : ""
            asynchronous: true; cache: false
            fillMode: Image.PreserveAspectCrop; clip: true
            sourceSize { width: 220; height: 124 }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tira.raiz.ajustar(["fondo", ficha.ruta]) }
    }
}
