// WiFi, Bluetooth, luz nocturna y Mochila. Lo que el equipo no tiene no se dibuja.
import QtQuick
import Quickshell

Row {
    id: fila
    required property var raiz
    property bool elegida: false
    property int cual: 0
    readonly property var tema: raiz.tema
    readonly property var todos: [
        { clave: "wifi", glifo: "󰖩", apagado: "󰖪", texto: raiz.ajustes.wifi && raiz.ajustes.red || "WiFi" },
        { clave: "bluetooth", glifo: "󰂯", apagado: "󰂲", texto: "Bluetooth" },
        { clave: "nocturna", glifo: "󰌵", apagado: "󰌶", texto: "Luz cálida" },
        { clave: "mochila", glifo: "󰸐", apagado: "󰸐", texto: "Mochila" }
    ].filter(x => typeof raiz.ajustes[x.clave] === "boolean")
    visible: todos.length > 0
    spacing: 8
    onElegidaChanged: if (elegida) cual = 0
    function mover(lado) { cual = Math.max(0, Math.min(todos.length - 1, cual + lado)); }
    function entrar() { tocar(todos[cual]?.clave); }
    function tocar(clave) {
        if (!clave) return;
        if (clave === "mochila") raiz.encenderMochila(); else raiz.ajustar(["alternar", clave]);
    }

    Repeater {
        // Por número: si fuera la lista, cada lectura volvería a crear los botones
        model: fila.todos.length
        Rectangle {
            id: boton
            required property int index
            readonly property var dato: fila.todos[index] ?? { clave: "", texto: "", glifo: "", apagado: "" }
            readonly property bool activo: fila.raiz.ajustes[dato.clave] === true
            width: (fila.width - fila.spacing * (fila.todos.length - 1)) / fila.todos.length
            height: 62
            radius: activo ? 20 : 31 // encendido, más cuadrado: Material 3
            color: activo ? fila.tema.acento : fila.tema.alto
            border { width: fila.elegida && fila.cual === index ? 2 : 0; color: fila.tema.texto }
            opacity: fila.raiz.cambiando === dato.clave ? 0.6 : 1
            scale: zona.pressed ? 0.94 : 1
            Behavior on radius { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on scale { NumberAnimation { duration: 120 } }
            readonly property color tinta: activo ? fila.tema.sobreAcento : fila.tema.texto
            Column {
                anchors.centerIn: parent
                width: parent.width - 14
                spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: boton.activo ? boton.dato.glifo : boton.dato.apagado; color: boton.tinta; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 21 } }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: boton.dato.texto; textFormat: Text.PlainText; elide: Text.ElideRight; color: boton.tinta; font { family: "Google Sans Flex"; pixelSize: 12; weight: Font.Medium } }
            }
            MouseArea { id: zona; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fila.tocar(boton.dato.clave) }
        }
    }
}
