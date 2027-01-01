#!/usr/bin/env bash
# Pruebas de shell/bin/genero.sh (con curl simulado: no sale a la red).
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
export TMP
trap 'rm -rf "$TMP"' EXIT

fails=0
es() { # nombre esperado obtenido
  if [ "$2" = "$3" ]; then echo "ok    $1"; else
    echo "FAIL  $1"; printf '      esperado: %q\n      obtenido: %q\n' "$2" "$3"; fails=$((fails + 1)); fi
}
mkdir -p "$TMP/bin"
cat >"$TMP/bin/curl" <<'F'
#!/bin/bash
printf '%s|' "$@" >>"$TMP/log"; echo >>"$TMP/log"
[ -z "$SIN_RED" ] || exit 6
a="$*" sale=
while [ $# -gt 0 ]; do case $1 in -o) sale=$2 ;; esac; shift; done
case $a in
  *itunes*) cp "$TMP/hay" "$sale" ;;
  *deezer*/search*) cp "$TMP/deezer" "$sale" 2>/dev/null || exit 22 ;;
  *deezer*/album/*) cp "$TMP/disco-${a##*/}" "$sale" ;;
esac
F
chmod +x "$TMP/bin/curl"
export SIN_RED=
genero() { : >"$TMP/log"; XDG_CACHE_HOME="$TMP/cache" XDG_CONFIG_HOME="$TMP/config" PATH="$TMP/bin:$PATH" timeout 10 "$ROOT/shell/bin/genero.sh" "$@" 2>/dev/null | tr '\t\n' '>|'; echo "${PIPESTATUS[0]}" >"$TMP/rc"; }
hay() { # ARTISTA=GÉNERO[=CANCIÓN[=AÑO]]...
  rm -rf "$TMP/cache" "$TMP/deezer"
  printf '%s\n' "$@" | jq -R 'split("=") | {artistName: .[0], primaryGenreName: .[1], trackName: (.[2] // "Otra"), releaseDate: "\(.[3] // 2001)-01-01"}' | jq -s '{results: .}' >"$TMP/hay"
}
deezer() { # ARTISTA=GÉNERO=CANCIÓN=AÑO...: un disco por cada una
  printf '%s\n' "$@" | jq -R 'split("=") | {artist: {name: .[0]}, title: .[2], album: {id: input_line_number}}' | jq -s '{data: .}' >"$TMP/deezer"
  local n=0 x; for x; do n=$((n + 1)); jq -n --arg x "$x" '$x | split("=") | {release_date: "\(.[3])-01-01", genres: {data: [{name: .[1]}]}}' >"$TMP/disco-$n"; done
}

hay 'Ana=Bandas sonoras' 'Ana=Hip-Hop/Rap' 'Ana & Luis=Hip-Hop/Rap' 'Otra=Rock' 'Otra=Rock' 'Otra=Rock'
es del_artista "rap>Hip-Hop/Rap>>todo|" "$(genero 'Tema (Official Video) [4K]' 'Ana - Topic')"
es pregunta_limpio 1 "$(grep -c 'term=Tema Ana|' "$TMP/log")"
es de_la_cache "rap>Hip-Hop/Rap>>todo| 0" "$(genero 'Tema (Official Video) [4K]' 'Ana - Topic') $(grep -c . "$TMP/log")"
while IFS='|' read -r g e; do hay "Ana=$g"; es "$g" "$e>$g>>todo|" "$(genero Tema Ana)"; done <<'F'
Metal|rock
Electrónica|electronica
Urbano latino|urbano
Latin Trap|urbano
R&B/Soul|rnb
Lo-Fi Hip-Hop|lofi
Música mexicana|latina
Salsa y tropical|latina
Jazz|calma
Baladas y boleros|bolero
Pop en español|pop
F
hay 'Ana=Infantil'; es sin_estilo " 0" "$(genero Tema Ana) $(cat "$TMP/rc")"
hay 'Otra=Rock'; es no_inventa " 0" "$(genero Tema Ana) $(cat "$TMP/rc")"
hay 'Ana=Rock'; es sin_red " 1" "$(SIN_RED=1 genero Tema Ana) $(cat "$TMP/rc")"
es vuelve_a_intentar "rock>Rock>>todo|" "$(genero Tema Ana)"
es sin_artista " 0 0" "$(genero Tema '') $(cat "$TMP/rc") $(grep -c . "$TMP/log")"
genero '' Ana >/dev/null; es sin_titulo "2 0" "$(cat "$TMP/rc") $(grep -c . "$TMP/log")"

# Manda la canción, no el artista; y con o sin acentos es la misma
hay 'Ana=Rock' 'Ana=Rock' 'Ana=Hip-Hop/Rap=Téma (En vivo)'
es de_la_cancion "rap>Hip-Hop/Rap>>|" "$(genero Tema Ana)"
hay 'Valentín Ñandú=Salsa y tropical'; es acentos "latina>Salsa y tropical>>todo|" "$(genero Tema 'Valentin Nandu')"
hay 'Ana=Música mexicana'; deezer 'Ana=Reggaetón=Tema=2023' 'Ana=Rock=Otra=2023' 'Eva=Rock=Tema=2023'
es de_deezer "urbano>Reggaetón>>|" "$(genero Tema Ana)"
es sin_deezer "latina>Música mexicana>>todo|" "$(hay 'Ana=Música mexicana'; genero Tema Ana)"

# Ningún catálogo nombra los corridos tumbados: música mexicana a secas, desde 2019
hay 'Ana=Música mexicana=Tema=2023'
es tumbado "tumbado>Corridos tumbados>>tumbado|" "$(genero Tema Ana)"
es tumbado_de_la_cache "tumbado>Corridos tumbados>>tumbado| 0" "$(genero Tema Ana) $(grep -c . "$TMP/log")"
deezer 'Ana=Música Mexicana=Tema=1998'; rm -rf "$TMP/cache"; es de_siempre "latina>Música mexicana>>|" "$(genero Tema Ana)"
deezer 'Ana=Banda/Grupero=Tema=2023'; rm -rf "$TMP/cache"; es banda "latina>Música mexicana>>|" "$(genero Tema Ana)"

# «Canta y Produce»: el catálogo solo tiene a uno de los dos
hay 'Canta=Hip-Hop/Rap'; es colaboracion "rap>Hip-Hop/Rap>>todo|" "$(genero Tema 'Canta y Produce')"
hay 'Otro=Rock'; genero Tema 'Canta y Produce' >/dev/null
es prueba_con_el_primero 1 "$(grep -c 'term=Tema Canta|' "$TMP/log")"

# Un opening: lo versionan muchos en discos de anime, y también sale quien lo canta
anime() { jq --arg n "$1" --arg g "$2" '.results += [range($n | tonumber) | {artistName: "Versión \(.)", primaryGenreName: $g, trackName: "Tema", collectionName: "Anime Hits"}]' "$TMP/hay" >"$TMP/mas" && mv "$TMP/mas" "$TMP/hay"; }
hay 'Ana Ono=J-pop=Tema'; anime 8 Anime; es opening "anime>Anime>>|" "$(genero Tema 'Ono Ana')"
hay 'Ana=J-pop=Tema'; anime 7 Anime; es pocas_versiones "pop>J-pop>>|" "$(genero Tema Ana)"
hay 'Ana=K-pop=Tema'; anime 9 Anime; es mismo_titulo_de_otro_genero "pop>K-pop>>|" "$(genero Tema Ana)"
hay 'Eva=Rock'; anime 9 Anime; es opening_de_otra_persona " 0" "$(genero Tema Ana) $(cat "$TMP/rc")"

# Vocaloid lo dicen el tema, quien canta o el disco; una persona llamada Miku no cuenta
hay 'Ana=Pop=Tema'; es voz_en_el_tema "anime>Vocaloid>>|" "$(genero 'Tema (feat. Hatsune Miku)' Ana)"
deezer 'Ana=Pop=Tema=2013'; jq '. + {title: "Ana Miku 3"}' "$TMP/disco-1" >"$TMP/mas" && mv "$TMP/mas" "$TMP/disco-1"
es voz_en_el_disco "anime>Vocaloid>>|" "$(genero Tema Ana)"
hay 'Miku Ono=Pop=Tema'; es no_es_la_voz "pop>Pop>>|" "$(genero Tema 'Miku Ono')"

# Como en YouTube: con quien canta delante, el título en dos idiomas y otra manera de escribir el nombre
hay 'Shiina Ono=Anime=Tema' 'Shiina Ono=Rock'; es de_youtube "anime>Anime>>|" "$(genero '椎名(siina) - Theme / Tema' siinaono)"
hay 'Ana=Rock=Tema' 'Ana=Pop=Ana' 'Ana=Pop=Ana'; es quien_canta_no_es_el_tema "rock>Rock>>|" "$(genero 'Ana - Tema' Ana)"
hay 'Ana=Rock=Tema' 'Ana=Pop'; es entre_comillas_japonesas "rock>Rock>>|" "$(genero '【MV】Ana「Tema」Official Music Video' Ana)"

# El mismo género con dos nombres, y los discos de rap que están en «Urbano latino»
hay 'Ana=Pop=Tema' 'Ana=Pop=Tema' 'Ana=Hip-Hop/Rap=Tema'; deezer 'Ana=Rap/Hip Hop=Tema=2006' 'Ana=Rap/Hip Hop=Tema=2006'; es un_genero_con_dos_nombres "rap>Rap/Hip Hop>>|" "$(genero Tema Ana)"
hay 'Ana=Urbano latino=Tema' 'Ana=Urbano latino=Tema'; deezer 'Ana=Rap/Hip Hop=Tema=2006'; es rap_en_urbano "rap>Rap/Hip Hop>>|" "$(genero Tema Ana)"
deezer 'Ana=Rap/Hip Hop=Tema=2021' 'Ana=Rap/Hip Hop=Tema=2021' 'Ana=Rap/Hip Hop=Tema=2021' 'Ana=Reggaetón=Tema=2021'; rm -rf "$TMP/cache"; es regueton_de_verdad "urbano>Urbano latino>>|" "$(genero Tema Ana)"

# Un nombre corto no es un pedazo de otro, y una banda sonora no es banda
hay 'Los Anados=Salsa y tropical=Tema' 'Ana=J-pop=Tema' 'Anabel=Rock=Tema' 'Anabel=Rock=Tema'; es nombre_corto "pop>J-pop>>|" "$(genero Tema Ana)"
hay 'Ana=Bandas sonoras=Tema'; es banda_sonora " 0" "$(genero Tema Ana) $(cat "$TMP/rc")"

# Lo elegido manda y no pregunta; sin estilo, sigue el del catálogo
hay 'Ana=Rock'; genero --poner urbano melancolia Tema Ana
es elegido "urbano>>melancolia| 0" "$(genero Tema Ana) $(grep -c . "$TMP/log")"
genero --poner '' euforia Tema Ana; es solo_animo "rock>Rock>euforia>todo|" "$(genero Tema Ana)"
rm -rf "$TMP/cache"; es animo_sin_red ">>euforia| 1" "$(SIN_RED=1 genero Tema Ana) $(cat "$TMP/rc")"
genero --poner '' '' Tema Ana; es olvidado "rock>Rock>>todo|" "$(genero Tema Ana)"

# Lo que dijo el oído queda en lugar del catálogo, y ya no hay duda; lo elegido sigue mandando
genero --oido tumbado Tema Ana >/dev/null; es del_oido "tumbado>Corridos tumbados>>| 0" "$(genero Tema Ana) $(grep -c . "$TMP/log")"
genero --oido lofi Tema Ana >/dev/null; es del_oido_sin_nombre "lofi>>>|" "$(genero Tema Ana)"
genero --poner rock '' Tema Ana; es elegido_sobre_el_oido "rock>>|" "$(genero Tema Ana)"

exit $fails
