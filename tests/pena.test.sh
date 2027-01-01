#!/usr/bin/env bash
# Pruebas de shell/quickshell/pena.js. Necesita node; sin él, no comprueba nada.
command -v node >/dev/null || { echo "falta node"; exit 0; }
cd "$(dirname "$0")/.." || exit 1
node - <<'F'
const fs = require("fs"), vm = require("vm"), c = vm.createContext({});
vm.runInContext(fs.readFileSync("shell/quickshell/pena.js", "utf8").replace(".pragma library", ""), c);
let fallos = 0;
const es = (nombre, esperado, versos) => {
    const bien = c.triste(versos) === esperado;
    console.log(`${bien ? "ok   " : "FAIL "} ${nombre}`); if (!bien) fallos++;
};
const nada = Array.from({ length: 10 }, (_, i) => `verso ${i} de la calle`);
es("neutra", false, nada);
es("triste", true, [...nada, "me dejaste aquí", "no paro de llorar", "cuánto te extraño"]);
es("en inglés", true, [...nada, "I still miss you", "all these tears", "I'm so lonely"]);
es("la pena para bailarla", false, [...nada, "ya no hay que llorar", "se va el dolor", "se fue la pena", "a bailar", "a gozar", "arriba"]);
es("repetir un verso no cuenta", false, [...nada, "llorar", "llorar", "llorar", "llorar"]);
es("muy corta", false, ["llorar", "triste"]);
es("sin letra", false, []);
process.exit(fallos ? 1 : 0);
F
