// La guitarra eléctrica: una línea encendida que sigue la melodía y deja un rastro que se apaga.
import QtQuick
import QtQuick.Shapes

Item {
    id: filo
    property color color
    property real fuerza: 0       // de 0 a 1, cuánto se oye
    property var rastro: []       // las últimas notas, de 0 (grave) a 1
    property var oidas: []        // sin suavizar: una nota suelta que se cuela no la mueve
    readonly property int largo: 60
    opacity: fuerza
    visible: fuerza > 0.02
    onVisibleChanged: if (!visible) rastro = oidas = []
    function seguir(nota: real): void {
        oidas = [...oidas.slice(-8), nota];
        const medio = [...oidas].sort((a, b) => a - b)[oidas.length >> 1], n = rastro.length;
        if (!n) { rastro = [medio]; return; }
        const va = rastro[n - 1], venia = n > 1 ? va - rastro[n - 2] : 0;
        rastro = [...rastro.slice(1 - largo), va + venia * 0.62 + (medio - va) * 0.12]; // se desliza, como al estirar la cuerda
    }
    function punto(i: int): point { // lo último, a la derecha
        return Qt.point(width * 0.9 - (rastro.length - 1 - i) * width * 0.9 / (largo - 1), height * (0.9 - 0.8 * Math.max(0, Math.min(1, rastro[i]))));
    }
    Repeater {
        model: 4 // por tramos: el más viejo, más apagado
        Shape {
            id: tramo
            required property int index
            readonly property real vivo: (index + 1) / 4
            readonly property var puntos: {
                const r = [], n = filo.rastro.length, paso = filo.largo / 4, desde = n - (4 - index) * paso;
                for (let i = Math.max(0, desde); i <= Math.min(n - 1, desde + paso); i++) r.push(filo.punto(i));
                return r.length > 1 ? r : [];
            }
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: Qt.alpha(filo.color, 0.16 * tramo.vivo); strokeWidth: 16; fillColor: "transparent"; capStyle: ShapePath.FlatCap; joinStyle: ShapePath.RoundJoin; PathPolyline { path: tramo.puntos } }
            ShapePath { strokeColor: Qt.alpha(filo.color, 0.75 * tramo.vivo); strokeWidth: 1 + 4 * tramo.vivo; fillColor: "transparent"; capStyle: ShapePath.FlatCap; joinStyle: ShapePath.RoundJoin; PathPolyline { path: tramo.puntos } }
            ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.9 * tramo.vivo * tramo.vivo); strokeWidth: 1.6; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: tramo.puntos } }
        }
    }
    Rectangle { // la punta
        readonly property point donde: filo.rastro.length ? filo.punto(filo.rastro.length - 1) : Qt.point(0, 0)
        visible: filo.rastro.length > 0
        width: 9; height: 9; radius: 4.5; x: donde.x - 4.5; y: donde.y - 4.5; color: "white"
        Rectangle { z: -1; anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: Qt.alpha(filo.color, 0.4) }
    }
}
