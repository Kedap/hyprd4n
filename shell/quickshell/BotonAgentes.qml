// En el centro de control: cuántos agentes esperan o terminaron, y abre su panel.
import QtQuick

Rectangle {
    id: boton
    required property var raiz
    property bool elegida: false
    readonly property var tema: raiz.tema
    readonly property string resumen: {
        const n = e => raiz.agentes.filter(a => a.estado === e).length;
        const espera = n("blocked"), listo = n("done"), trabaja = n("working");
        return [espera && espera + (espera === 1 ? " espera" : " esperan"), listo && listo + (listo === 1 ? " terminó" : " terminaron"),
            trabaja && trabaja + (trabaja === 1 ? " trabaja" : " trabajan")].filter(x => x).join(", ");
    }
    function mover(lado) {} // ←→ no hacen nada en esta fila
    function entrar() { raiz.abrir("agentes", raiz.pantalla); }
    height: 44
    radius: 22
    color: tema.alto
    border { width: elegida ? 2 : 0; color: tema.texto }
    scale: zona.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 120 } }

    component Letra: Text {
        anchors.verticalCenter: parent.verticalCenter
        color: boton.tema.texto
        textFormat: Text.PlainText
        font { family: "Google Sans Flex"; pixelSize: 14; weight: Font.Medium }
    }
    component Icono: Letra { font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 19 } }
    Icono { id: robot; anchors { left: parent.left; leftMargin: 18 }
        text: "󰚩" }
    Letra { anchors { left: robot.right; leftMargin: 10 }
        text: "Agentes" }
    Letra { anchors { right: flecha.left; rightMargin: 8 }
        text: boton.resumen; color: boton.tema.suave; font.pixelSize: 13 }
    Icono { id: flecha; anchors { right: parent.right; rightMargin: 14 }
        text: "󰅂"; color: boton.tema.suave }
    MouseArea { id: zona; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: boton.entrar() }
}
