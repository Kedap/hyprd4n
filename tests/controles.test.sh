#!/usr/bin/env bash
# Pruebas del centro de control. Red, energía, luz y fondo son falsos: no cambia nada del equipo.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
C="$ROOT/shell/bin/controles.sh"
TMP=$(mktemp -d); export TMP
trap 'rm -rf "$TMP"' EXIT
exec </dev/null
fails=0
es() { # nombre esperado obtenido
  if [ "$2" = "$3" ]; then echo "ok    $1"; else
    echo "FAIL  $1"; printf '      esperado: %q\n      obtenido: %q\n' "$2" "$3"; fails=$((fails + 1)); fi
}
falso() { printf '#!/bin/bash\n%s\n' "$2" >"$TMP/bin/$1"; chmod +x "$TMP/bin/$1"; }
mkdir -p "$TMP"/{bin,sin,run,home/.cache/hypr-shell,home/Wallpapers/diurno,home/Wallpapers/nocturno}
falso nmcli 'case "$*" in
  "-t -f WIFI g") echo "${WIFI:-enabled}" ;;
  "-t -f TYPE,STATE,CONNECTION dev") printf "%b" "${DEVS-wifi:connected:Casa \\\\: 5G\nloopback:connected (externally):lo\n}" ;;
  *) echo "nmcli $*" >>"$TMP/log" ;; esac'
falso bluetoothctl 'case $1 in show) [ -z "$SIN_BT" ] && echo "	Powered: ${BT:-no}" ;; *) echo "bluetoothctl $*" >>"$TMP/log" ;; esac'
falso rfkill 'echo "rfkill $*" >>"$TMP/log"'
falso pgrep '[ -n "$NOCHE" ]'
falso pkill 'echo "pkill $*" >>"$TMP/log"'
falso gammastep 'echo gammastep >>"$TMP/log"'
falso busctl 'case "$*" in
  *get-property*ActiveProfile) [ -z "$SIN_PERFILES" ] && echo "s \"balanced\"" ;;
  *get-property*Profiles) echo "aa{sv} 2 2 \"Profile\" s \"power-saver\" \"Driver\" s \"tuned\" 2 \"Profile\" s \"balanced\" \"Driver\" s \"tuned\"" ;;
  *) echo "perfil ${*: -1}" >>"$TMP/log" ;; esac'
falso date 'echo "${HORA:-12}"'
con() { env -u HYPRLAND_INSTANCE_SIGNATURE HOME="$TMP/home" XDG_RUNTIME_DIR="$TMP/run" PATH="${RUTA:-$TMP/bin:$PATH}" timeout 10 "$C" "$@"; }
de() { con estado | jq -r "$1"; }
veces() { grep -c -- "$1" "$TMP/log"; }
: >"$TMP/log"

es encendido "true Casa : 5G" "$(de '"\(.wifi) \(.red)"')"
es wifi_apagado "false" "$(WIFI=disabled de .wifi)"
es sin_antena_de_wifi "null" "$(DEVS='ethernet:connected:Cable\n' de .wifi)"
es bluetooth "false true null" "$(de .bluetooth) $(BT=yes de .bluetooth) $(SIN_BT=1 de .bluetooth)"
es nocturna "false true" "$(de .nocturna) $(NOCHE=1 de .nocturna)"
es energia "balanced power-saver,balanced" "$(de '"\(.energia) \(.perfiles | join(","))"')"
es sin_energia "null 0" "$(SIN_PERFILES=1 de '"\(.energia) \(.perfiles | length)"')"

for f in "diurno/a b.png" "diurno/c.JPG" "diurno/nota.txt" "nocturno/n.webp"; do echo x >"$TMP/home/Wallpapers/$f"; done
es fondos_de_dia "a b.png,c.JPG" "$(de '[.fondos[] | split("/")[-1]] | join(",")')"
es fondos_de_noche "n.webp" "$(HORA=22 de '[.fondos[] | split("/")[-1]] | join(",")')"
ln -s "$TMP/home/Wallpapers/diurno/c.JPG" "$TMP/home/.cache/hypr-shell/fondo"
es fondo_actual "c.JPG" "$(de '.fondo | split("/")[-1]')"

: >"$TMP/log"; con alternar wifi; WIFI=disabled con alternar wifi
es alternar_wifi "nmcli radio wifi off|nmcli radio wifi on" "$(paste -sd'|' "$TMP/log")"
: >"$TMP/log"; con alternar bluetooth; BT=yes con alternar bluetooth
es alternar_bluetooth "rfkill unblock bluetooth|bluetoothctl power on|bluetoothctl power off" "$(paste -sd'|' "$TMP/log")"
: >"$TMP/log"; con alternar nocturna; sleep .3; es encender_nocturna 1 "$(veces ^gammastep)"
: >"$TMP/log"; NOCHE=1 con alternar nocturna; es apagar_nocturna 1 "$(veces 'pkill.*gammastep')"
: >"$TMP/log"; con energia power-saver; es poner_energia "perfil power-saver" "$(cat "$TMP/log")"
: >"$TMP/log"; con energia 'x;ls'; es energia_rara "2 0" "$? $(veces .)"
con alternar todo 2>/dev/null; es alternar_raro 2 $?
echo x >"$TMP/fuera.png"; con fondo "$TMP/fuera.png" 2>/dev/null; es fondo_de_otra_carpeta 2 $?
con fondo "$TMP/home/Wallpapers/../../fuera.png" 2>/dev/null; es fondo_que_se_escapa 2 $?

for p in bash env jq cat readlink dirname find sort timeout grep sed cut head; do ln -s "$(command -v $p)" "$TMP/sin/$p"; done
ln -s "$TMP/bin/date" "$TMP/sin/date"
es sin_nada_instalado "null null null null" "$(RUTA="$TMP/sin" con estado | jq -r '"\(.wifi) \(.bluetooth) \(.nocturna) \(.energia)"')"
exit $fails
