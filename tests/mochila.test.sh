#!/usr/bin/env bash
# Pruebas del modo Mochila. Todo lo que toca el equipo (bloqueo, energía, red) es falso.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
MODO="$ROOT/shell/bin/modo.sh"
TMP=$(mktemp -d)
export TMP
trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$TMP"' EXIT
exec </dev/null

fails=0
es() { # nombre esperado obtenido
  if [ "$2" = "$3" ]; then echo "ok    $1"; else
    echo "FAIL  $1"; printf '      esperado: %q\n      obtenido: %q\n' "$2" "$3"; fails=$((fails + 1)); fi
}
falso() { printf '#!/bin/bash\n%s\n' "$2" >"$TMP/bin/$1"; chmod +x "$TMP/bin/$1"; }
mkdir -p "$TMP"/{bin,run/hypr/s,bat/BAT1,hw/hwmon0,config/tmux-agent,home}
falso systemd-inhibit 'echo "inhibe $1" >>"$TMP/log"; while [ "${1#--}" != "$1" ]; do shift; done; "$@"'
falso hyprctl 'case $1 in locked) cat "$TMP/locked" ;; dispatch) echo "$*" >>"$TMP/log" ;; esac'
falso hyprlock '[ -n "$SIN_BLOQUEO" ] || echo true >"$TMP/locked"'
falso pidof 'exit 1'
falso systemctl 'case $1 in is-active) [ -z "$SIN_SSH" ] ;; *) echo "systemctl $*" >>"$TMP/log" ;; esac'
falso tailscale '[ "$1" = status ] && echo "{\"BackendState\": \"${TS:-Running}\"}" || echo "{\"RunSSH\": false}"'
falso busctl 'case $* in *get-property*) echo "s \"balanced\"" ;; *) echo "perfil ${*: -1}" >>"$TMP/log" ;; esac'
falso curl 'echo "push ${*: -1}" >>"$TMP/log"; exit ${CURL_RC:-0}'
falso notify-send 'echo "aviso $1" >>"$TMP/log"'
falso pkill ':'
: >"$TMP/config/tmux-agent/ntfy.curl"; echo coretemp >"$TMP/hw/hwmon0/name"
sleep 100 & echo $! >"$TMP/run/hypr/s/hyprland.lock"
pon() { echo "$1" >"$TMP/bat/BAT1/capacity"; echo "$2" >"$TMP/bat/BAT1/status"; echo "$3" >"$TMP/hw/hwmon0/temp1_input"; }
modo() {
  HOME="$TMP/home" XDG_RUNTIME_DIR="$TMP/run" XDG_CONFIG_HOME="$TMP/config" XDG_CACHE_HOME="$TMP/home" HYPRLAND_INSTANCE_SIGNATURE=s \
    HYPR_PERFIL=lite QUICKSHELL=no-existe BATERIAS="$TMP/bat" SENSORES="$TMP/hw" MOCHILA_CADA=.2 MOCHILA_CALOR=2 PATH="$TMP/bin:$PATH" "$MODO" "$@"
}
clase() { modo | jq -r '.class // "-"'; }
nuevo() { modo no; sleep .3; : >"$TMP/log"; echo false >"$TMP/locked"; pon 80 Discharging 50000; }
veces() { grep -c -- "$1" "$TMP/log"; }

nuevo; es revisar_todo_bien "0 " "$(o=$(modo revisar); echo "$? $o")"
es revisar_manda_aviso 1 "$(veces '^push')"
es revisar_sin_red "1" "$(TS=Stopped modo revisar | grep -c Tailscale)"
es revisar_sin_ssh "1" "$(SIN_SSH=1 modo revisar | grep -c SSH)"
es revisar_sin_telefono "1" "$(CURL_RC=22 modo revisar | grep -c teléfono)"
pon 25 Discharging 50000; es revisar_poca_bateria "1" "$(modo revisar | grep -c '25 %')"
rm -r "$TMP/bat/BAT1"; es revisar_sin_bateria "0 " "$(o=$(modo revisar); echo "$? $o")"; mkdir "$TMP/bat/BAT1"

nuevo; modo mochila
es mochila_encendida "mochila true" "$(clase) $(cat "$TMP/locked")"
es mochila_inhibe_tapa 1 "$(veces 'inhibe --what=sleep:handle-lid-switch$')"
es mochila_apaga_pantalla 1 "$(veces 'dpms.*off')"
sleep .5; es mochila_ahorra "perfil power-saver" "$(grep ^perfil "$TMP/log")"
echo false >"$TMP/locked"; sleep .8
es desbloquear_la_termina "- perfil balanced" "$(clase) $(grep ^perfil "$TMP/log" | tail -1)"

nuevo; modo mochila; modo despierto; sleep .6
es cambiar_a_despierto "despierto" "$(clase)"

nuevo; SIN_BLOQUEO=1 modo mochila 2>/dev/null
es sin_bloqueo_no_hay_mochila "- 1" "$(clase) $(veces '^aviso')"

nuevo; modo mochila; : >"$TMP/log"; pon 20 Discharging 50000; sleep 1
es avisa_una_vez_al_20 "mochila 1" "$(clase) $(veces '^push.*20 %')"
pon 10 Discharging 50000; sleep 2.5
es suspende_al_10 "- 1 1" "$(clase) $(veces '^push.*10 %') $(veces '^systemctl suspend')"

# Primero se enchufa: a la vez, el vigilante podría leer el 5 % nuevo con el «gastando» viejo
nuevo; modo mochila; pon 80 Charging 50000; sleep .5; pon 5 Charging 50000; sleep 1
es cargando_no_suspende "mochila 0" "$(clase) $(veces '^systemctl suspend')"
pon 80 Discharging 95000; sleep .3; pon 80 Discharging 50000; sleep 1.2
es pico_de_calor_no_suspende 0 "$(veces '^systemctl suspend')"
pon 80 Discharging 95000; sleep 4
es calor_sostenido_suspende "- 1 1" "$(clase) $(veces '^push.*95 °C') $(veces '^systemctl suspend')"

# --- desde el centro de control: revisa, pregunta si falta algo y bloquea ---
falso rofi 'cat >/dev/null; echo "rofi" >>"$TMP/log"; echo "${ELIGE:-0}"'
panel() { HOME="$TMP/home" XDG_RUNTIME_DIR="$TMP/run" XDG_CONFIG_HOME="$TMP/config" XDG_CACHE_HOME="$TMP/home" HYPRLAND_INSTANCE_SIGNATURE=s \
  HYPR_PERFIL=lite QUICKSHELL=no-existe BATERIAS="$TMP/bat" SENSORES="$TMP/hw" MOCHILA_CADA=.2 PATH="$TMP/bin:$PATH" "$ROOT/shell/bin/controles.sh" alternar mochila; }
nuevo; panel; es panel_enciende "mochila 0" "$(clase) $(veces ^rofi)"
panel; sleep .3; es panel_apaga "-" "$(clase)"
nuevo; TS=Stopped panel; es panel_pregunta_si_falta_algo "- 1" "$(clase) $(veces ^rofi)"

# --- mochila-mode: la misma Mochila, por SSH ---
modo no; ORDEN="$ROOT/bin/mochila-mode"; NTFY="$TMP/config/tmux-agent/ntfy.curl"
falso hyprctl 'case "$*" in
  "instances -j") cat "$TMP/instancias" ;;
  "--instance s eval "*"modo.sh"*mochila*) echo sesion >>"$TMP/log"; [ -n "$SIN_BLOQUEO" ] || echo "1 mochila" >"$XDG_RUNTIME_DIR/hypr-modo-s" ;;
esac'
falso systemd-run 'echo "run $*" >>"$TMP/log"; case "$*" in *--on-active*) ;; *) : >"$TMP/unidad" ;; esac'
falso systemctl 'case "$*" in *is-active*) [ -e "$TMP/unidad" ] ;; *stop*mochila.service*) rm -f "$TMP/unidad" ;; esac'
orden() { XDG_RUNTIME_DIR="$TMP/run" XDG_CONFIG_HOME="$TMP/config" XDG_CACHE_HOME="$TMP/home" PATH="$TMP/bin:$PATH" bash "$ORDEN" "$@" 2>&1; }
echo '[{"instance":"oculta","time":9},{"instance":"s","time":1}]' >"$TMP/instancias"; : >"$TMP/log"

es on_usa_la_sesion "0 1 0" "$(orden on >/dev/null; echo "$? $(veces ^sesion) $(veces ^run)")"
es status_en_la_sesion "0 activa (escritorio)" "$(o=$(orden status); echo "$? $o")"
orden off >/dev/null; es off_en_la_sesion "3 apagada" "$(o=$(orden status); echo "$? $o")"
es on_si_no_bloquea_falla 1 "$(SIN_BLOQUEO=1 MOCHILA_ESPERA=1 orden on >/dev/null; echo $?)"
: >"$TMP/log"; orden on 30 >/dev/null; es on_con_tiempo 1 "$(veces '^run .*--on-active=30m.* off$')"; orden off >/dev/null

echo '[]' >"$TMP/instancias"; : >"$TMP/log"
es on_sin_escritorio "0 1" "$(orden on >/dev/null; echo "$? $(veces '^run .*handle-lid-switch')")"
es status_sin_escritorio "0 activa (sin escritorio)" "$(o=$(orden status); echo "$? $o")"
orden off >/dev/null; es off_sin_escritorio 3 "$(orden status >/dev/null; echo $?)"
es minutos_raros "2 2 2" "$(for m in 0 1000 '5;ls'; do orden on "$m" >/dev/null; echo $?; done | xargs)"

# El tema de la versión anterior pasa al único archivo, sin enseñarlo ni pisar uno que ya exista
rm -r "$TMP/config/tmux-agent"; mkdir -p "$TMP/config/mochila-mode"; viejo=mochila-$(printf 'a%.0s' {1..48})
echo "$viejo" >"$TMP/config/mochila-mode/topic"
es migra_tema "0  600 url = \"https://ntfy.sh/$viejo\"" "$(o=$(orden migrar); echo "$? $o $(stat -c %a "$NTFY") $(cat "$NTFY")")"
echo 'url = "https://ntfy.sh/otro"' >"$NTFY"; orden migrar; es migrar_no_pisa 'url = "https://ntfy.sh/otro"' "$(cat "$NTFY")"
es topic_lo_dice otro "$(orden topic)"
rm -r "$TMP/config/tmux-agent" "$TMP/config/mochila-mode"
es topic_lo_crea "si 600" "$(orden topic | grep -qE '^agentes-[a-f0-9]{48}$' && echo si) $(stat -c %a "$NTFY")"
exit $fails
