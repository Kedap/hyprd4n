// La entrada del estribillo en los animes, con barrer(): franjas que cruzan la tarjeta y, un instante, líneas
// de velocidad finas e irregulares, desde los bordes y sin llegar al verso.
import QtQuick
import QtQuick.Shapes

Item {
    id: impetu
    property real fuerza: 0      // de 0 a 1, cuánto se ven las líneas
    property int trazo: 0        // al cambiar, otro dibujo
    property real centro: height / 2
    property var colores: ["white"]
    function barrer(): void { trazo++; cruza.restart(); destello.restart(); }
    NumberAnimation { id: destello; target: impetu; property: "fuerza"; from: 0.45; to: 0; duration: 700; easing.type: Easing.OutQuad }

    readonly property var lineas: {
        const r = [], n = 26, lejos = Math.hypot(width, height);
        if (!visible || !width) return r;
        for (let i = 0; i < n; i++) {
            const azar = k => { const v = Math.sin((i + 1) * 12.9898 + k * 78.233 + trazo * 37.719) * 43758.5453; return v - Math.floor(v); };
            const a = (i + 0.9 * azar(1)) * 2 * Math.PI / n, grueso = 0.006 + 0.022 * azar(2) * azar(2);
            const hueco = 1 + 0.55 * azar(3), x = width / 2, y = centro;
            r.push([Qt.point(x + Math.cos(a) * width * 0.47 * hueco, y + Math.sin(a) * 74 * hueco),
                Qt.point(x + Math.cos(a - grueso) * lejos, y + Math.sin(a - grueso) * lejos),
                Qt.point(x + Math.cos(a + grueso) * lejos, y + Math.sin(a + grueso) * lejos)]);
        }
        return r;
    }
    Shape {
        anchors.fill: parent
        opacity: impetu.fuerza
        preferredRendererType: Shape.CurveRenderer
        ShapePath { fillColor: impetu.colores[0]; strokeColor: "transparent"; strokeWidth: 0; PathMultiline { paths: impetu.lineas } }
    }
    Repeater {
        model: 3
        Rectangle {
            id: franja
            required property int index
            property real va: 0
            width: [90, 34, 12][index]; height: impetu.height * 1.6; y: -impetu.height * 0.3
            x: -260 + (impetu.width + 520) * va; rotation: 24
            visible: va > 0 && va < 1; opacity: 0.55
            color: impetu.colores[index % impetu.colores.length]
            Connections { target: cruza; function onStarted() { pasa.restart(); } }
            SequentialAnimation {
                id: pasa
                PropertyAction { target: franja; property: "va"; value: 0 }
                PauseAnimation { duration: 70 * franja.index }
                NumberAnimation { target: franja; property: "va"; to: 1; duration: 520; easing.type: Easing.InOutQuad }
            }
        }
    }
    PauseAnimation { id: cruza; duration: 1 }
}
