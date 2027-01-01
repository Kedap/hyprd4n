#!/usr/bin/env bash
# Pruebas de comun/rofi/tarea.sh, sin red y con un llavero falso.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
export TMP
trap 'rm -rf "$TMP"' EXIT

fails=0
es() { # nombre esperado obtenido
  if [ "$2" = "$3" ]; then echo "ok    $1"; else
    echo "FAIL  $1"; printf '      esperado: %q\n      obtenido: %q\n' "$2" "$3"; fails=$((fails + 1)); fi
}

mkdir -p "$TMP/bin" "$TMP/home"
# rofi falso: cada apertura toma una línea "código texto" y anota sus argumentos
cat >"$TMP/bin/rofi" <<'F'
#!/bin/bash
cat >/dev/null
printf '%s ' "$@" | tr '\n' ' ' >>"$TMP/rofi.args"; echo >>"$TMP/rofi.args"
read -r rc salida <"$TMP/guion"; sed -i 1d "$TMP/guion"
[ -z "$salida" ] || printf '%s\n' "$salida"
exit "${rc:-1}"
F
# curl falso: cada POST toma una línea "salida http" de red
cat >"$TMP/bin/curl" <<'F'
#!/bin/bash
printf '%s\n' "$*" >>"$TMP/curl.args"
case "$*" in
  */projects/*) cat >/dev/null; echo '{"name":"Codefy"}'; exit 0 ;;
esac
cat >>"$TMP/curl.config"
while [ $# -gt 0 ]; do
  case $1 in --data-binary) cat "${2#@}" >"$TMP/cuerpo" ;; -o) destino=$2 ;; esac
  shift
done
read -r rc http <"$TMP/red"; sed -i 1d "$TMP/red"
if [ "$http" = 200 ]; then cat "$TMP/respuesta" >"$destino"; fi
printf '%s' "${http:-000}"
exit "$rc"
F
cat >"$TMP/bin/secret-tool" <<'F'
#!/bin/bash
echo "$*" >>"$TMP/llavero.args"
case $1 in
  lookup) [ -s "$TMP/token" ] && cat "$TMP/token" ;;
  store) [ ! -e "$TMP/sin_llavero" ] && cat >"$TMP/token" ;;
esac
F
printf '#!/bin/sh\nprintf "%%s|" "$@" >>"$TMP/avisos"\n' >"$TMP/bin/notify-send"
chmod +x "$TMP/bin/"*

con_hora='{"content":"Revisar PR","project_id":"9","due":{"date":"2027-01-02T09:00:00"}}'
correr() { # RESPUESTA RED, luego un "código texto" por apertura de rofi
  printf '%s' "$1" >"$TMP/respuesta"; printf '%b\n' "$2" >"$TMP/red"; shift 2
  rm -f "$TMP"/{avisos,cuerpo,rofi.args,curl.args,curl.config,llavero.args}
  printf '%s\n' "$@" >"$TMP/guion"
  HOME="$TMP/home" PATH="$TMP/bin:$PATH" HYPR_ESQUEMA="$ROOT/tests/fixtures/caelestia-scheme.json" \
    timeout 10 "$ROOT/comun/rofi/menu.sh" tarea 2>"$TMP/err"
}
avisos() { cat "$TMP/avisos" 2>/dev/null; }
tiene() { case $2 in *"$1"*) echo si ;; *) echo no ;; esac; }
aperturas() { wc -l <"$TMP/rofi.args"; }

echo tok123 >"$TMP/token"
correr "$con_hora" "0 200" "0 Revisar PR mañana 9am #codefy"
es manda_el_texto "Revisar PR mañana 9am #codefy|true" "$(jq -r '"\(.text)|\(.auto_reminder)"' "$TMP/cuerpo")"
es punto_de_la_api si "$(tiene 'https://api.todoist.com/api/v1/tasks/quick' "$(cat "$TMP/curl.args")")"
es token_por_stdin 'header = "Authorization: Bearer tok123"' "$(cat "$TMP/curl.config")"
es token_fuera_de_argumentos no "$(tiene tok123 "$(cat "$TMP/curl.args")")"
es aviso_titulo si "$(tiene 'Revisar PR' "$(avisos)")"
es aviso_fecha_y_proyecto si "$(tiene 'sábado 2/01/2027, 09:00 · Codefy' "$(avisos)")"
es con_hora_suena no "$(tiene 'no sonará' "$(avisos)")"

correr '{"content":"x","project_id":"9","due":{"date":"2027-01-02"}}' "0 200" "0 x mañana"
es sin_hora si "$(tiene 'Sin hora: no sonará' "$(avisos)")"
correr '{"content":"x","project_id":"9","due":null}' "0 200" "0 x"
es sin_fecha si "$(tiene 'Sin fecha: no sonará' "$(avisos)")"

raro='Año "A&B" <b> \ $(id)'
correr "$(jq -n --arg c "$raro" '{content:$c,project_id:"9",due:null}')" "0 200" '0 Año "A&B" <b> \ $(id)'
es texto_intacto "$raro" "$(jq -r .text "$TMP/cuerpo")"
es aviso_escapado si "$(tiene 'Año "A&amp;B" &lt;b&gt;' "$(avisos)")"

correr "$con_hora" "" "1"
es escape_no_manda no "$([ -e "$TMP/curl.args" ] && echo si || echo no)"
correr "$con_hora" "" "0   "
es vacio_no_manda no "$([ -e "$TMP/curl.args" ] && echo si || echo no)"

correr "$con_hora" "6 000\n0 200" "0 Comprar pan" "0 Comprar pan"
es sin_red_conserva_el_texto "2 si si" "$(aperturas) $(tiene '-filter Comprar pan' "$(sed -n 2p "$TMP/rofi.args")") $(tiene 'Sin conexión' "$(sed -n 2p "$TMP/rofi.args")")"
correr "$con_hora" "28 000" "0 Comprar pan" "1"
es espera_cortada "si si" "$(tiene '-filter Comprar pan' "$(sed -n 2p "$TMP/rofi.args")") $(tiene 'pudo crearse' "$(sed -n 2p "$TMP/rofi.args")")"
correr "$con_hora" "0 500" "0 Comprar pan" "1"
es error_del_servidor si "$(tiene 'pudo crearse' "$(sed -n 2p "$TMP/rofi.args")")"

correr "$con_hora" "0 401\n0 200" "0 Comprar pan" "0  nuevo456 " "0 Comprar pan"
es token_rechazado "nuevo456 si si" "$(cat "$TMP/token") $(tiene -password "$(sed -n 2p "$TMP/rofi.args")") $(tiene '-filter Comprar pan' "$(sed -n 3p "$TMP/rofi.args")")"
es token_nuevo_en_uso si "$(tiene 'Bearer nuevo456' "$(cat "$TMP/curl.config")")"
es token_no_sale_del_llavero no "$(tiene nuevo456 "$(cat "$TMP/llavero.args" "$TMP/curl.args" "$TMP/avisos")")"

rm "$TMP/token"
correr "$con_hora" "0 200" '0 malo"x' "0 bueno1" "0 Comprar pan"
es token_raro_se_rechaza "bueno1 3" "$(cat "$TMP/token") $(aperturas)"
rm "$TMP/token"; touch "$TMP/sin_llavero"
correr "$con_hora" "" "0 bueno1"
es llavero_falla "no si" "$([ -e "$TMP/curl.args" ] && echo si || echo no) $(tiene llavero "$(avisos)")"

exit $fails
