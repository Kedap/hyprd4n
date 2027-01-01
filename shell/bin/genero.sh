#!/usr/bin/env bash
# Cómo baila la isla con una canción: el género, de los catálogos públicos de iTunes y Deezer (sin cuenta), y lo que
# hayas elegido tú, que manda.
# Uso: genero.sh TÍTULO ARTISTA
#      genero.sh --poner ESTILO ÁNIMO TÍTULO ARTISTA   (vacíos: el del catálogo, y ninguno)
#      genero.sh --oido ESTILO TÍTULO ARTISTA          (lo que dijo oido.py, en vez del catálogo)
# Imprime "estilo<TAB>género<TAB>ánimo<TAB>duda"; sin género si el estilo es elegido. La duda es lo que
# oido.py puede aclarar: "tumbado", o "todo" si solo se conoce al artista. Estilos: rock, electronica,
# urbano, rap, rnb, lofi, latina, tumbado, bolero, anime, calma, pop. Ánimos: melancolia, romantica, euforia.
# Falla solo si no pudo preguntar. El catálogo queda en ~/.cache/hypr-shell/generos y lo elegido, en
# ~/.config/hypr-shell/bailes.
set -euo pipefail
poner=
if [ "${1:-}" = --poner ] && [ $# = 5 ]; then poner=1 estilo=$2 animo=$3; shift 3; fi
oido=
if [ "${1:-}" = --oido ] && [ $# = 4 ]; then oido=$2; shift 2; fi
titulo=${1:-} artista=${2:-}
[ -n "$titulo" ] || { echo "uso: genero.sh [--poner ESTILO ÁNIMO] TÍTULO ARTISTA" >&2; exit 2; }

clave=$(printf '%s\n' "$titulo" "$artista" | sha1sum | cut -c1-40)
elegido="${XDG_CONFIG_HOME:-$HOME/.config}/hypr-shell/bailes/$clave"
if [ -n "$poner" ]; then
  if [ -z "$estilo$animo" ]; then rm -f "$elegido"; exit 0; fi
  mkdir -p "${elegido%/*}"
  printf '%s|%s\n' "$estilo" "$animo" >"$elegido"
  exit 0
fi
estilo='' animo=''
if [ -f "$elegido" ]; then IFS='|' read -r estilo animo <"$elegido" || true; fi
if [ -n "$estilo" ]; then printf '%s\t\t%s\n' "$estilo" "$animo"; exit 0; fi
decir() { # la línea del catálogo (estilo, género y duda), con el ánimo
  local linea=$1$'\t'
  if [ -n "$1" ]; then printf '%s\t%s\t%s\n' "${linea%%$'\t'*}" "$(cut -f2 <<<"$linea")" "$animo"$'\t'"$(cut -f3 <<<"$linea")"; elif [ -n "$animo" ]; then printf '\t\t%s\n' "$animo"; fi
}
[ -n "$artista" ] || { decir ''; exit 0; }

dir="${XDG_CACHE_HOME:-$HOME/.cache}/hypr-shell/generos"
mkdir -p "$dir"
guardado="$dir/$clave"
if [ -n "$oido" ]; then
  nombre=
  case $oido in tumbado) nombre='Corridos tumbados' ;; latina) nombre='Música latina' ;; esac
  printf '%s\t%s\t\n' "$oido" "$nombre" >"$guardado"
  exit 0
fi
# Si no estaba, se vuelve a preguntar al día siguiente
if [ -s "$guardado" ] || [ -n "$(find "$guardado" -mtime -1 2>/dev/null)" ]; then decir "$(cat "$guardado")"; exit 0; fi

# YouTube adorna los nombres: "Tema (Official Video) [4K]", "Ana - Topic", "Ana - Theme / Tema"
limpio=$(sed -E 's/ *[([][^])]*[])]//g; s/【[^】]*】//g; s/[「」『』]/ \/ /g; s/ +(feat|ft)\..*//I; s/ *(official *)?(music|lyric)? *video *$//I; s/^[ /]+|[ /]+$//g' <<<"$titulo")
quien=$(sed -E 's/ - Topic$//; s/VEVO$//; s/(, | & | feat\. | ft\. ).*//I' <<<"$artista")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# shellcheck disable=SC2016 # las variables son de jq
COMUN='
  def igualar: gsub("[áàäâãÁÀÄÂÃ]"; "a") | gsub("[éèëêÉÈËÊ]"; "e") | gsub("[íìïîÍÌÏÎ]"; "i")
    | gsub("[óòöôõÓÒÖÔÕ]"; "o") | gsub("[úùüûÚÙÜÛ]"; "u") | gsub("[ñÑ]"; "n") | ascii_downcase;
  # Lo japonés se escribe de dos maneras: shi o si
  def junto: igualar | gsub("[^\\p{L}\\p{N}]"; "") | gsub("shi"; "si") | gsub("chi"; "ti") | gsub("tsu"; "tu");
  # Un nombre corto, solo como palabra entera: «Ana» no es de «Anabel»
  def nombra($q): junto as $n | if ($q | length) > 4 then $n | contains($q)
    else $n == $q or any(igualar | splits("[^\\p{L}\\p{N}]+"); junto == $q) end;
  def suyo(a): (a // "" | junto) as $a | ($quien | junto) as $q
    | $q != "" and ((a // "" | nombra($q)) or (($a | length) > 3 and ($q | contains($a))));
  def mismo(t): (t // "" | gsub(" *[(\\[][^)\\]]*[)\\]]"; "") | junto) as $t | $t != "" and ($t == ($tema | junto)
    or ($t != ($quien | junto) and any($tema | splits(" +[-–|/] +|／"); junto == $t)));
  def estilo:
    if test("sonora|soundtrack"; "i") then empty # «Bandas sonoras» no es banda
    elif test("anime|vocaloid"; "i") then "anime"
    elif test("lo-?fi|chill"; "i") then "lofi"
    elif test("balad|bolero"; "i") then "bolero"
    elif test("rock|metal|punk|alternativ|grunge|indie"; "i") then "rock"
    elif test("electr|dance|house|techno|trance|dubstep|disco"; "i") then "electronica"
    elif test("hip.?hop|\\brap"; "i") then "rap"
    elif test("urban|reg+ae?t|trap|funk"; "i") then "urbano"
    elif test("r&b"; "i") then "rnb"
    elif test("mexican|salsa|cumbia|bachata|merengue|tropical|banda|norte|ranchera|mariachi|regional"; "i") then "latina"
    elif test("jazz|cl[aá]sic|classical|ambient|blues|folk|cantautor|singer|new age|soul|instrumental|ac[uú]stic|country|reggae"; "i") then "calma"
    elif test("pop"; "i") then "pop"
    else empty end;
'
pedir() { curl -fsS --proto '=https' --max-time 10 -A 'hypr-isla/1.0' -o "$tmp/$1" -G "${@:2}"; }
buscar() { # ARTISTA: deja $tmp/listo; termina si no pudo preguntar
  pedir itunes https://itunes.apple.com/search --data-urlencode "term=${limpio:-$titulo} $1" \
    -d entity=song -d limit=25 -d country=MX -d lang=es_mx || { decir ''; exit 1; }
  # Deezer conoce más canciones, pero el género lo da el disco. Si falla, queda iTunes
  echo '{}' >"$tmp/deezer"; : >"$tmp/discos"
  pedir deezer https://api.deezer.com/search --data-urlencode "q=${limpio:-$titulo} $1" -d limit=15 || echo '{}' >"$tmp/deezer"
  local id
  while read -r id; do
    pedir disco "https://api.deezer.com/album/$id" && cat "$tmp/disco" >>"$tmp/discos"
  done < <(jq -r --arg quien "$1" --arg tema "${limpio:-$titulo}" "$COMUN"'
    [.data[]? | select(suyo(.artist.name) and mismo(.title)) | .album.id] | unique | .[:4][]' "$tmp/deezer" 2>/dev/null)
  # Mandan los discos donde está esta misma canción; si no hay, lo que más canta ese artista
  jq -rn --arg quien "$1" --arg todo "$titulo $artista" --arg tema "${limpio:-$titulo}" --slurpfile i "$tmp/itunes" --slurpfile d "$tmp/discos" "$COMUN"'
    [$i[0].results[]? | select(suyo(.artistName))
      | {genero: .primaryGenreName, fecha: .releaseDate, misma: mismo(.trackName), disco: .collectionName}] as $suyas
    # Las voces de Vocaloid no son un género del catálogo: las nombran el tema, quien canta o el disco
    | (($todo | test("hatsune *miku|初音ミク|vocaloid|ボカロ|kagamine|鏡音|megurine|巡音|kasane *teto|重音テト"; "i"))
      or ([$todo, ($suyas[] | select(.misma) | .disco), $d[].title] | any(. // "" | test("\\bmiku\\b|vocaloid"; "i")) and ($quien | test("\\bmiku\\b"; "i") | not))) as $voz
    | ([$suyas[] | select(.misma)] + [$d[] | .release_date as $f | .genres.data[]? | {genero: .name, fecha: $f}]) as $esta
    | ([$esta[].fecha // empty | .[:4] | select(. > "1900")] | min) as $ano
    | ([$esta, $suyas] | map(map(. + {estilo: (.genero // "" | estilo)})) | map(select(length > 0)) | .[0] // []) as $votos
    # «Hip-Hop/Rap» y «Rap/Hip Hop» son lo mismo: se cuentan por estilo, y dentro gana el nombre que más sale
    | def nombre: group_by(.genero) | max_by(length) // [] | .[0];
      ($votos | group_by(.estilo) | max_by(length) // [] | nombre) as $gana
    # El rap y el reguetón andan revueltos: si alguno dice reguetón, lo es; si no, basta con que uno diga rap
    | (if ["urbano", "rap"] | index($gana.estilo // "") | not then null
       elif any($votos[]; .genero | test("reg+aet"; "i")) then [$votos[] | select(.estilo == "urbano")] | nombre
       elif any($votos[]; .genero | test("^latino$|pop latin"; "i")) then null
       else [$votos[] | select(.estilo == "rap")] | nombre end // $gana) as $gana
    # Ningún catálogo nombra los corridos tumbados: son la música mexicana a secas desde 2019
    | if $voz then "anime\tVocaloid\t"
      elif $gana == null then empty
      elif ($gana.genero | test("m[uú]sica mexicana"; "i")) and ($ano // "") >= "2019"
        and ([$esta[].genero // "" | select(test("banda|ranchera|norte|mariachi|cumbia"; "i"))] | length) == 0
      then "tumbado\tCorridos tumbados\ttumbado"
      else "\($gana.estilo)\t\($gana.genero)\t\(if ($esta | map(select(.genero // "" | estilo)) | length) > 0 then "" else "todo" end)" end' >"$tmp/listo"
}
buscar "$quien"
# «Ana y Luis» puede ser un dúo o una colaboración: si el dúo no está, se prueba con quien va primero
if [ ! -s "$tmp/listo" ] && [[ $quien == *" y "* ]]; then buscar "${quien%% y *}"; fi
# Un opening sale como J-pop o rock, pero lo versionan en decenas de discos de anime, que nombran a quien lo canta
case $(cut -f2 "$tmp/listo") in
  '' | J-[Pp]op | Pop | Rock)
    pedir anime https://itunes.apple.com/search --data-urlencode "term=${limpio:-$titulo} anime" \
      -d entity=song -d limit=50 -d country=MX -d lang=es_mx || { decir "$(cat "$tmp/listo")"; exit 0; } # sin guardarlo
    if jq -e --arg quien "$quien" --arg tema "${limpio:-$titulo}" "$COMUN"'
      ([.results[]? | select(mismo(.trackName)) | select("\(.primaryGenreName) \(.collectionName)" | test("anime|アニメ"; "i")) | .artistName] | unique | length) >= 8
      and ([$quien | splits(" +") | junto | select(. != "")] as $partes
        | any(.results[]?; "\(.artistName) \(.trackName)" | . as $n | all($partes[]; . as $p | $n | nombra($p))))' "$tmp/anime" >/dev/null; then
      printf 'anime\tAnime\t\n' >"$tmp/listo"
    fi ;;
esac
mv "$tmp/listo" "$guardado"
# Solo los 300 últimos
find "$dir" -type f -printf '%T@ %p\n' | sort -rn | tail -n +301 | cut -d' ' -f2- | xargs -r -d '\n' rm -f
decir "$(cat "$guardado")"
