.pragma library
// Si una letra, en español o inglés, parece triste: cuántos versos distintos hablan de pena y cuántos de fiesta.
// Se equivoca (hay canciones que hablan de llorar y son para bailar), así que solo sirve para proponerlo.
const PENA = /\b(llor\w*|lagrimas?|trist\w*|dol(or|ores|io|ia|iendo|ido)|duele\w*|sufr\w*|extran(o|a|as|ar|aba|andote|arte)|adios|despedida|soledad|solo|sola|herid\w*|cicatri\w*|murio|muri\w*|muerte|morir\w*|muero|perdi|perdid\w*|perder(te|la|lo)|olvid\w*|rot[oa]s?|vaci[oa]|arrepent\w*|culpa|fracas\w*|ausencia|depre\w*|ansiedad|infierno|te fuiste|se fue|te vas|me dejaste|me dejo|sin ti|ya no (estas|esta|vuelv\w*|me|te|soy|hay)|nunca volv\w*|no volv\w*|hace falta|haces falta|falta de|tu falta|pena|penas|llanto|sangr\w*|triste\w*|melancol\w*|cry\w*|tears?|lonely|alone|hurts?|pain|miss you|goodbye|broken|sad|sorry|lost|lose|die|dying|regrets?|without you|empty)\b/;
const FIESTA = /\b(fiesta\w*|bail\w*|goz\w*|arriba|celebr\w*|brind\w*|salud|feliz|felic\w*|alegr\w*|disfrut\w*|parrand\w*|fest|pist(o|a|e|ear|eando)|loquear|locura|rumba|sabor|mueve\w*|menea\w*|perre\w*|salt(a|ar|en|ando)|gan(o|e|ar|ando|amos|ador)|rey|reyes|campeon\w*|cima|triunf\w*|exito\w*|risa|rei[rmn]\w*|reir|vivir mi vida|manos|party\w*|danc\w*|happy|celebrat\w*|tonight|clap|jump\w*|shake|shuffl\w*|good time|champion\w*|win|winning|king|have fun)\b/;

function llana(t) { return t.toLowerCase().replace(/[áéíóúüñ]/g, c => "aeiouun"["áéíóúüñ".indexOf(c)]); }
function triste(versos) {
    const distintos = [...new Set(versos.map(v => llana(v).trim()))].filter(v => v), n = distintos.length;
    if (n < 10) return false;
    const pena = distintos.filter(v => PENA.test(v)).length / n, fiesta = distintos.filter(v => FIESTA.test(v)).length / n;
    return pena >= (fiesta < 0.02 ? 0.14 : 0.17) && pena > 1.5 * fiesta;
}
