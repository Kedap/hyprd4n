// El bajo: tres cuerdas gruesas que alguien jala con fuerza, una por cada altura de nota.
import QtQuick
import QtQuick.Shapes

Item {
    id: bajo
    property color color
    property color otro            // el de los golpes más fuertes
    function jalar(fuerza: real, tono: real): void { jalon(2 - Math.round(tono * 2), fuerza); } // la más grave, abajo
    signal jalon(cual: int, fuerza: real)

    Repeater {
        model: 3
        Shape {
            id: cuerda
            required property int index
            property real fuerza: 0
            property real vaiven: 0     // cuánto lleva vibrando, en medias vueltas
            readonly property real panza: 38 * fuerza
            width: bajo.width; height: 2
            y: bajo.height * (index + 0.5) / 3
            preferredRendererType: Shape.CurveRenderer
            function curva(alto: real): list<point> { // una sola panza, como vibra una cuerda larga
                const r = [];
                for (let i = 0; i <= 40; i++) r.push(Qt.point(width * i / 40, alto * Math.pow(Math.sin(Math.PI * i / 40), 0.8)));
                return r;
            }
            ShapePath { // el borrón de la vibración
                fillColor: Qt.alpha(bajo.color, 0.28 * cuerda.fuerza); strokeColor: "transparent"; strokeWidth: 0
                PathPolyline { path: [...cuerda.curva(cuerda.panza), ...cuerda.curva(-cuerda.panza).reverse()] }
            }
            ShapePath {
                fillColor: "transparent"; strokeWidth: 3.5 + 1.5 * cuerda.index + 4 * cuerda.fuerza
                strokeColor: Qt.tint(Qt.alpha(bajo.color, 0.55 + 0.45 * cuerda.fuerza), Qt.alpha(bajo.otro, cuerda.fuerza * 0.6))
                PathPolyline { path: cuerda.curva(cuerda.panza * Math.cos(Math.PI * cuerda.vaiven)) }
            }
            Connections {
                target: bajo
                function onJalon(cual: int, fuerza: real) { if (cual === cuerda.index) { suelta.stop(); cuerda.fuerza = fuerza; cuerda.vaiven = 0; suelta.start(); } }
            }
            ParallelAnimation {
                id: suelta
                NumberAnimation { target: cuerda; property: "fuerza"; to: 0; duration: 520; easing.type: Easing.OutQuad }
                NumberAnimation { target: cuerda; property: "vaiven"; from: 0; to: 9; duration: 520 }
            }
        }
    }
}
