#!/usr/bin/env bash
# Pruebas de shell/quickshell/rimas.js. Necesita node; sin él, no comprueba nada.
command -v node >/dev/null || { echo "falta node"; exit 0; }
cd "$(dirname "$0")/.." || exit 1
node - <<'F'
const fs = require("fs"), vm = require("vm"), c = vm.createContext({});
vm.runInContext(fs.readFileSync("shell/quickshell/rimas.js", "utf8").replace(".pragma library", ""), c);
let fallos = 0;
const es = (nombre, esperado, obtenido) => {
    const bien = JSON.stringify(esperado) === JSON.stringify(obtenido);
    console.log(bien ? `ok    ${nombre}` : `FAIL  ${nombre}: ${JSON.stringify(obtenido)}`); if (!bien) fallos++;
};
for (const [palabra, toda, vocales] of [["cantado", "ado", "ao"], ["corazón", "on", "o"], ["ciudad", "ad", "a"], ["sueño", "eño", "eo"],
    ["baile", "aile", "ae"], ["río", "io", "io"], ["mágico", "agico", "aio"], ["¡Guerra!", "erra", "ea"]]) es(palabra, { toda, vocales }, c.sonido(palabra));
es("sin letras", null, c.sonido("2006"));
es("el final y la de dentro", [2, 3], c.delVerso(["la noche va cayendo", "yo sigo escribiendo corriendo", "sin parar"], 1));
es("solo con las vocales", [1], c.delVerso(["una casa", "la mañana"], 1));
es("no riman", [], c.delVerso(["uno solo", "dos perros", "tres luces"], 1));
es("repetir no es rimar", [], c.delVerso(["otra vez", "otra vez"], 1));
es("entre paréntesis no cuenta", [1], c.delVerso(["lo cantado", "lo bailado (hey hey)"], 1));
es("verso vacío", [], c.delVerso(["lo cantado", "", "lo bailado"], 1));
process.exit(fallos ? 1 : 0);
F
