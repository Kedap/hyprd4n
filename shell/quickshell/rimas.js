.pragma library
// Qué palabras riman en una letra en español. Los finales de verso, con los dos versos de antes y los dos de
// después (basta con las vocales); las de dentro, solo si suenan igual desde la vocal fuerte.

// Cómo suena una palabra desde su vocal fuerte: { toda: "ado", vocales: "ao" }
function sonido(palabra) {
    let p = palabra.toLowerCase().replace(/[^a-záéíóúüñ]/g, "");
    if (!p) return null;
    p = p.replace(/qu(?=[eiéí])/g, "k").replace(/gu(?=[eiéí])/g, "g").replace(/h/g, "").replace(/y$/, "i").replace(/ll|y/g, "y")
        .replace(/v/g, "b").replace(/z|c(?=[eiéí])/g, "s");
    const llana = s => s.replace(/[áéíóúü]/g, c => "aeiouu"["áéíóúü".indexOf(c)]);
    let desde = p.search(/[áéíóú]/);
    if (desde < 0) {
        // Cada sílaba, por su vocal: la fuerte de un diptongo, o cada una si son dos fuertes
        const golpes = [];
        for (const m of todas(p, /[iuü]?[aeo][iu]?|[iuü]+/g)) {
            const fuerte = m[0].search(/[aeo]/);
            golpes.push(m.index + (fuerte < 0 ? m[0].length - 1 : fuerte));
        }
        if (!golpes.length) return null;
        desde = golpes[Math.max(0, golpes.length - (/[aeiouns]$/.test(p) ? 2 : 1))];
    }
    const toda = llana(p.slice(desde));
    // Para la asonancia, los diptongos cuentan por su vocal fuerte
    const vocales = toda[0] + toda.slice(1).replace(/[iu](?=[aeo])/g, "");
    return { toda: toda, vocales: vocales.replace(/([aeo])[iu](?![aeo])/g, "$1").replace(/[^aeiou]/g, "") };
}
function todas(texto, busca) { const r = []; let m; while ((m = busca.exec(texto))) r.push(m); return r; }
function limpia(p) { return p.toLowerCase().replace(/[^a-záéíóúüñ]/g, ""); }

// versos: los textos. Devuelve, para el verso i, las posiciones de las palabras que riman
function delVerso(versos, i) {
    const palabras = t => t.replace(/\([^)]*\)/g, x => x.replace(/\S/g, "-")).split(/\s+/).filter(x => x);
    const ultima = t => { const p = palabras(t || "").filter(x => limpia(x)); return p.length ? p[p.length - 1] : ""; };
    const aqui = palabras(versos[i] || ""), fin = ultima(versos[i]), suena = sonido(fin), r = [];
    if (!suena) return r;
    const vecinas = [-2, -1, 1, 2].map(d => ultima(versos[i + d])).filter(p => p && limpia(p) !== limpia(fin)).map(sonido).filter(x => x);
    const rima = vecinas.some(v => v.toda === suena.toda || (v.vocales.length > 1 && v.vocales === suena.vocales));
    const donde = aqui.lastIndexOf(fin);
    aqui.forEach((p, k) => {
        if (k === donde) { if (rima) r.push(k); return; }
        const s = limpia(p).length > 3 && limpia(p) !== limpia(fin) ? sonido(p) : null;
        if (s && s.toda.length > 2 && [suena, ...vecinas].some(v => v.toda === s.toda)) r.push(k);
    });
    if (!rima && r.length) r.push(donde); // rima con las de dentro
    return r.sort((a, b) => a - b);
}
