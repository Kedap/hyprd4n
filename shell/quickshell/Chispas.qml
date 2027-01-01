// Chispas, confeti, gotas o corazones que salen volando: estallar(x, y, cuántas)
import QtQuick
import QtQuick.Particles

Item {
    id: chispas
    property bool activa: false // desde antes de estallar: al arrancar se pierde lo que salga
    property color color: "white"
    property var colores: []       // si hay, cada una toma uno
    property string pieza: ""      // "" puntos, "confeti", "lluvia", "corazon", "nota", "petalo", "sakura" o "humo"
    property bool puerros: false   // entre las flores de cerezo, el de Hatsune Miku
    property real viento: 0        // hacia la derecha; negativo, a la izquierda
    property real rapidez: 190
    property real abre: 180        // cuánto se abren: 180 a todos lados; menos, un chorro hacia arriba
    property real vida: 1100
    property real peso: 170        // hacia abajo; negativo, suben
    function estallar(x: real, y: real, cuantas: int): void { salida.burst(cuantas, x, y); }
    onPiezaChanged: sistema.reset() // al cambiar de estilo o de ánimo no quedan las de antes
    onActivaChanged: if (!activa) sistema.reset()
    ParticleSystem { id: sistema; running: chispas.activa }
    ItemParticle {
        system: sistema; fade: true
        delegate: Rectangle {
            id: trozo
            property string es
            property color suyo
            property bool bocanada: false
            readonly property bool pintada: es === "sakura" || es === "puerro"
            readonly property bool dibujada: es === "corazon" || es === "nota"
            // El color y la forma de cuando salió
            Component.onCompleted: {
                const c = chispas.colores.length ? chispas.colores[Math.floor(Math.random() * chispas.colores.length)] : chispas.color;
                suyo = Qt.lighter(c, 0.9 + Math.random() * 0.4);
                es = chispas.pieza;
                if (es === "humo") {
                    suyo = c; // pocos colores: la misma imagen sirve para todas
                    width = height = 70 + Math.random() * 60; bocanada = true; crece.start(); return;
                }
                if (es === "sakura") {
                    if (chispas.puerros && Math.random() < 0.1) es = "puerro";
                    width = es === "puerro" ? 15 : 9 + Math.random() * 9; height = es === "puerro" ? 45 : width;
                    planea.start(); return;
                }
                width = es === "lluvia" ? 2 : (es === "petalo" ? 7 : 4) + Math.random() * 7;
                height = es === "lluvia" ? 10 + Math.random() * 14 : es === "confeti" ? width * 1.8 : es === "petalo" ? width * 1.5 : width;
                radius = es === "confeti" ? 1 : width / 2;
                if (es === "petalo") { topLeftRadius = bottomRightRadius = 1; planea.start(); return; }
                rotation = es === "confeti" ? Math.random() * 180 : dibujada ? Math.random() * 40 - 20 : 0;
            }
            color: dibujada || bocanada || pintada ? "transparent" : suyo
            Image { // se deshace hacia el borde
                anchors.fill: parent; visible: trozo.bocanada
                source: trozo.bocanada ? "data:image/svg+xml," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><defs><radialGradient id="h"><stop offset="0" stop-color="${Qt.rgba(trozo.suyo.r, trozo.suyo.g, trozo.suyo.b, 1)}" stop-opacity=".13"/><stop offset="1" stop-color="${Qt.rgba(trozo.suyo.r, trozo.suyo.g, trozo.suyo.b, 1)}" stop-opacity="0"/></radialGradient></defs><circle cx="48" cy="48" r="48" fill="url(#h)"/></svg>`) : ""
            }
            Image { // el pétalo, con su muesca; o el puerro
                anchors.fill: parent; visible: trozo.pintada; sourceSize { width: 30; height: trozo.es === "puerro" ? 90 : 30 }
                source: !trozo.pintada ? "" : "data:image/svg+xml," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${trozo.es === "puerro" ? "16 48" : "24 24"}">` + (trozo.es === "puerro"
                    ? `<path d="M6.500 20C6 12 4 6 1 1c4 3 6 7 7 12C8 8 9 4 12 0c0 5-1 9-2 13 1-3 3-5 6-6-3 4-5 8-6 13z" fill="#3fae68"/><path d="M6.300 18h3.600v10H6.300z" fill="#9fd68f"/><path d="M6.300 26h3.600v19c0 2-3.600 2-3.600 0z" fill="#f3f8ea"/>`
                    : `<path d="M12 23C4 17 3 8 8 2l4 3.500L16 2c5 6 4 15-4 21z" fill="${Qt.rgba(trozo.suyo.r, trozo.suyo.g, trozo.suyo.b, 1)}"/>`) + "</svg>")
            }
            NumberAnimation { id: crece; target: trozo; property: "scale"; from: 0.5; to: 2.2; duration: 4500 }
            NumberAnimation { id: planea; target: trozo; property: "rotation"; from: Math.random() * 360; to: from + 160; duration: 4800 }
            Text { visible: trozo.dibujada; anchors.centerIn: parent; text: trozo.es === "nota" ? "󰝚" : "󰋑"; color: trozo.suyo; font { family: "CaskaydiaCove Nerd Font Propo"; pixelSize: 10 + trozo.width * 1.6 } }
        }
    }
    Emitter {
        id: salida
        system: sistema; enabled: false
        maximumEmitted: 300
        lifeSpan: chispas.vida; lifeSpanVariation: 400
        velocity: AngleDirection { angle: 270; angleVariation: chispas.abre; magnitude: chispas.rapidez; magnitudeVariation: chispas.rapidez * 0.7 }
        acceleration: PointDirection { x: chispas.viento; y: chispas.peso }
    }
}
