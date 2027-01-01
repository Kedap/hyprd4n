// Seis cuerdas de guitarra dibujadas por la letra: pasan entre verso y verso, siguen el contorno de cada
// uno y se abren alrededor del que suena. Vibran con la música (las graves, abajo y más gruesas), se
// rasguean con rasgar() y una púa recorre la de abajo del verso mientras se canta.
import QtQuick
import QtQuick.Shapes

Item {
    id: cuerdas
    property var barras: []       // 24 frecuencias, de graves a agudos, de 0 a 1
    property var colores: ["white"]
    property real centro: height / 2
    // Con letra, por dónde pasa cada cuerda, desde el centro, y el ancho del verso que rodea; sin ella, rectas
    property var alturas: []
    property var anchos: []
    property real tope: height    // más lejos del centro no se ven
    readonly property bool conLetra: alturas.length === 6
    property real pua: -1         // de 0 a 1, por dónde va el verso; -1 si no hay
    property real anchoPua: 0
    property bool abajo: true     // hacia dónde va el próximo rasgueo
    property real empuje: 0       // el bajo las levanta, más a las de abajo
    signal rasgueo()
    signal toque()
    function puntear(fuerza: real, tono: real): void { punteo(5 - Math.round(tono * 5), fuerza); } // la aguda, arriba
    signal punteo(cual: int, fuerza: real)
    property real muro: 0         // de 0 a 1: no dejan de temblar y se hacen franjas
    property real abre: 0         // de 0 a 1: se separan cuando entran todos
    function rasgar(): void { abajo = !abajo; rasgueo(); }

    Repeater {
        model: 6
        Shape {
            id: cuerda
            required property int index
            readonly property int orden: 5 - index                  // 0 es la más grave
            readonly property int lado: index < 3 ? -1 : 1          // encima o debajo del verso
            readonly property int lejos: index < 3 ? 2 - index : index - 3
            readonly property real quieta: lado * (cuerdas.conLetra ? 16 + 34 * lejos : 12 + 24 * lejos) // en las puntas
            property real abierta: cuerdas.conLetra ? cuerdas.alturas[index] : quieta
            property real llano: cuerdas.conLetra ? Math.min(0.78, Math.max(0.24, (cuerdas.anchos[index] + 24) / Math.max(1, width))) : 0.5
            Behavior on abierta { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
            Behavior on llano { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            readonly property bool conPua: index === 3 && cuerdas.pua >= 0
            readonly property real dondePua: 0.5 + (cuerdas.pua - 0.5) * cuerdas.anchoPua / Math.max(1, width)
            function altura(u: real): real {
                const t = Math.min(1, Math.min(u, 1 - u) / ((1 - llano) / 2));
                return (quieta + (abierta - quieta) * t * t * (3 - 2 * t)) * (1 + 0.12 * cuerdas.abre * Math.sin(Math.PI * u)) - cuerdas.empuje * (3 + 2 * index) * Math.sin(Math.PI * u)
                    + (conPua ? 5 * Math.exp(-Math.pow((u - dondePua) * width / 22, 2)) : 0); // la púa la empuja
            }
            readonly property color suya: cuerdas.colores[orden % cuerdas.colores.length]
            readonly property real golpe: Math.max(0, ...cuerdas.barras.slice(orden * 4, orden * 4 + 4))
            property real pulsada: 0
            readonly property real alto: (3 * golpe * golpe + 15 * pulsada + 11 * cuerdas.muro * (0.3 + 0.7 * golpe * golpe)) * (cuerdas.conLetra && !lejos ? 0.5 : 1) // sin tocar el verso
            width: cuerdas.width; height: 2; y: cuerdas.centro
            opacity: cuerdas.conLetra && Math.abs(cuerdas.alturas[index]) > cuerdas.tope ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 320 } }
            preferredRendererType: Shape.CurveRenderer
            // Lo que se ve de una cuerda al vibrar: sus dos extremos a la vez, sujeta por las puntas
            function vibrar(cara: int): list<point> {
                const r = [], ondas = 3 + orden;
                for (let i = 0; i <= 72; i++) {
                    const u = i / 72;
                    r.push(Qt.point(width * u, altura(u) + cara * alto * Math.sin(Math.PI * u) * Math.sin(Math.PI * ondas * u)));
                }
                return r;
            }
            ShapePath { // el muro: lo que barre al temblar
                fillColor: Qt.alpha(cuerda.suya, 0.38 * cuerdas.muro); strokeColor: "transparent"; strokeWidth: 0; fillRule: ShapePath.WindingFill
                PathPolyline { path: cuerdas.muro > 0.05 ? [...cuerda.vibrar(1), ...cuerda.vibrar(-1).reverse()] : [] }
            }
            ShapePath {
                strokeColor: Qt.alpha(cuerda.suya, 0.6 + 0.4 * cuerda.pulsada); fillColor: "transparent"; strokeWidth: 3.2 - 0.42 * cuerda.orden + 1.6 * Math.max(cuerda.pulsada, cuerdas.muro)
                PathPolyline { path: cuerda.vibrar(1) }
            }
            ShapePath {
                strokeColor: Qt.alpha(cuerda.suya, 0.35); fillColor: "transparent"; strokeWidth: 1
                PathPolyline { path: cuerda.vibrar(-1) }
            }
            Shape { // la púa
                visible: cuerda.conPua
                width: 14; height: 16; scale: 0.75; transformOrigin: Item.Top
                x: cuerda.width * cuerda.dondePua - 7; y: cuerda.altura(cuerda.dondePua) - 2 - 3 * cuerda.pulsada
                rotation: 14 * cuerda.pulsada
                preferredRendererType: Shape.CurveRenderer
                ShapePath { // la punta, hacia la cuerda
                    fillColor: cuerda.suya; strokeWidth: 0; strokeColor: "transparent"
                    PathSvg { path: "M7 0 C8.6 0 14 8.5 14 11.5 C14 15 10 16 7 16 C4 16 0 15 0 11.5 C0 8.5 5.4 0 7 0 Z" }
                }
            }
            Connections {
                target: cuerdas
                function onToque() { if (cuerda.index === 3) { pulsa.from = 0.45; pulsa.restart(); } }
                function onPunteo(cual: int, fuerza: real) {
                    const cerca = Math.abs(cual - cuerda.index);
                    if (cerca > 1 || rasga.running && cuerda.pulsada > fuerza) return;
                    rasga.stop(); pulsa.from = fuerza * (cerca ? 0.35 : 1); pulsa.restart();
                }
                function onRasgueo() { rasga.restart(); }
            }
            SequentialAnimation { // una tras otra, como la púa al pasar
                id: rasga
                PauseAnimation { duration: 38 * (cuerdas.abajo ? cuerda.index : cuerda.orden) }
                NumberAnimation { target: cuerda; property: "pulsada"; from: 1; to: 0; duration: 1100; easing.type: Easing.OutCubic }
            }
            NumberAnimation { id: pulsa; target: cuerda; property: "pulsada"; from: 0.45; to: 0; duration: 420; easing.type: Easing.OutCubic }
        }
    }
}
