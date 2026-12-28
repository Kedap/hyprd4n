// Una entre varias, en fila: el perfil de energía o la salida de audio.
import QtQuick

Row {
    id: fila
    required property var raiz
    property var opciones: []      // [{ clave, texto }]
    property string actual
    property bool elegida: false
    property int cual: 0
    signal elegido(string clave)
    spacing: 6
    onElegidaChanged: if (elegida) cual = Math.max(0, opciones.findIndex(o => o.clave === actual))
    function mover(lado) { cual = Math.max(0, Math.min(opciones.length - 1, cual + lado)); }
    function entrar() { if (opciones[cual]) elegido(opciones[cual].clave); }

    Repeater {
        model: fila.opciones.length
        Rectangle {
            id: boton
            required property int index
            readonly property var dato: fila.opciones[index] ?? { clave: "", texto: "" }
            readonly property bool activa: dato.clave === fila.actual
            width: (fila.width - fila.spacing * (fila.opciones.length - 1)) / fila.opciones.length
            height: 36
            radius: 18
            color: activa ? fila.raiz.tema.acento : fila.raiz.tema.alto
            border { width: fila.elegida && fila.cual === index ? 2 : 0; color: fila.raiz.tema.texto }
            Behavior on color { ColorAnimation { duration: 200 } }
            Text {
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: boton.dato.texto; textFormat: Text.PlainText; elide: Text.ElideRight
                color: boton.activa ? fila.raiz.tema.sobreAcento : fila.raiz.tema.texto
                font { family: "Google Sans Flex"; pixelSize: 13; weight: Font.Medium }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fila.elegido(boton.dato.clave) }
        }
    }
}
