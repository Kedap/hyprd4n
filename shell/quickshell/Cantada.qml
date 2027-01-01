// El verso que suena, palabra por palabra: la que toca salta sobre su etiqueta, y lo que va entre paréntesis,
// que es lo que gritan detrás, va en otro color.
import QtQuick

Item {
    id: cantada
    property string texto
    property int cantadas: 0       // cuántas letras van
    property font letra
    property real margen: 0
    property int paso: 170         // lo que tarda en saltar: menos si canta rápido
    property real empuje: 0        // el bajo, que también la mueve
    property color color
    property color otro
    property color oscuro
    readonly property var palabras: {
        const r = [], busca = /\S+/g; let dentro = false, m;
        while ((m = busca.exec(texto))) {
            if (m[0].includes("(")) dentro = true;
            r.push({ texto: m[0], desde: m.index, hasta: m.index + m[0].length, coro: dentro });
            if (m[0].includes(")")) dentro = false;
        }
        return r;
    }
    TextEdit { // solo mide dónde cae cada una
        id: regla
        width: cantada.width; leftPadding: cantada.margen; rightPadding: cantada.margen
        text: cantada.texto; font: cantada.letra; wrapMode: TextEdit.Wrap; horizontalAlignment: TextEdit.AlignHCenter
        opacity: 0; enabled: false; readOnly: true; activeFocusOnPress: false
    }
    Repeater {
        model: cantada.palabras
        Item {
            id: palabra
            required property var modelData
            required property int index
            readonly property rect sitio: { regla.contentWidth; regla.contentHeight; return modelData.desde < regla.length ? regla.positionToRectangle(modelData.desde) : Qt.rect(0, 0, 0, 0); }
            readonly property bool ya: cantada.cantadas > modelData.desde
            readonly property bool ahora: ya && cantada.cantadas <= modelData.hasta + 1
            x: sitio.x; y: sitio.y; width: voz.implicitWidth; height: sitio.height
            z: ahora ? 1 : 0
            scale: ahora ? 1.05 : 1
            rotation: ahora ? (index % 2 ? 2.5 : -2.5) : 0
            transform: Scale { origin { x: palabra.width / 2; y: palabra.height / 2 } xScale: 1 + (palabra.ahora ? 0.12 * cantada.empuje : 0); yScale: xScale }
            Behavior on scale { NumberAnimation { duration: cantada.paso; easing.type: Easing.OutBack; easing.overshoot: 5 } }
            Behavior on rotation { NumberAnimation { duration: cantada.paso; easing.type: Easing.OutBack } }
            Rectangle {
                anchors { fill: parent; leftMargin: -4; rightMargin: -4 }
                radius: 9; color: palabra.modelData.coro ? cantada.otro : cantada.color
                visible: palabra.ahora
            }
            Text {
                id: voz
                text: palabra.modelData.texto; textFormat: Text.PlainText; font: cantada.letra
                color: palabra.ahora ? cantada.oscuro : !palabra.ya ? "white" : palabra.modelData.coro ? cantada.otro : cantada.color
                opacity: palabra.ya ? 1 : 0.6
            }
        }
    }
}
