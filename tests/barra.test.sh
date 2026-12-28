#!/usr/bin/env bash
# Pruebas de los módulos propios de la barra, con un tmux aislado y un rbw falso.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
export TMP REAL_TMUX
REAL_TMUX=$(command -v tmux)
SRV="hypr-barra-test-$$"
trap '"$REAL_TMUX" -L "$SRV" kill-server 2>/dev/null; rm -rf "$TMP"' EXIT
exec </dev/null

fails=0
es() { # nombre esperado obtenido
  if [ "$2" = "$3" ]; then echo "ok    $1"; else
    echo "FAIL  $1"; printf '      esperado: %q\n      obtenido: %q\n' "$2" "$3"; fails=$((fails + 1)); fi
}
mkdir -p "$TMP/bin" "$TMP/sin"
printf '#!/bin/sh\n[ "$1" = unlocked ] && exit ${RBW:-0}\necho "rbw $*" >>"$TMP/log"\n' >"$TMP/bin/rbw"
printf '#!/bin/sh\necho "hyprctl $*" >>"$TMP/log"\n' >"$TMP/bin/hyprctl"
printf '#!/bin/sh\necho "pkill $*" >>"$TMP/log"\n' >"$TMP/bin/pkill"
chmod +x "$TMP/bin/"*
PATH="$TMP/bin:$PATH"
BIN="$ROOT/shell/bin"
unset TMUX_PANE

# --- agentes ---
export TMUX="$TMP/no-hay-servidor,0,0"
es sin_tmux '0 ""' "$(o=$("$BIN/agentes.sh"); echo "$? $(jq -c .text <<<"$o")")"

env -u TMUX "$REAL_TMUX" -L "$SRV" -f /dev/null new-session -d -s t -x 200 -y 50 'sleep 600'
SOCKET=$(env -u TMUX "$REAL_TMUX" -L "$SRV" display -p '#{socket_path}')
export TMUX="$SOCKET,0,0"
for i in 2 3 4; do tmux new-window -d -t t: 'sleep 600'; done
mapfile -t P < <(tmux list-panes -a -F '#{pane_id}')
pon() { tmux set-option -p -t "$1" @agent_pane_state "$2"; tmux set-option -p -t "$1" @agent_name "$3"; }
texto() { "$BIN/agentes.sh" | jq -r .text; }

pon "${P[0]}" working Claude; pon "${P[1]}" done Codex
es nadie_espera "" "$(texto)"
pon "${P[2]}" blocked Claude
es espera_uno "Claude espera" "$(texto)"
pon "${P[3]}" blocked 'pi "<b>&'
es espera_dos "2 esperan" "$(texto)"
pon "${P[2]}" working Claude
es nombre_raro 'pi &quot;&lt;b&gt;&amp; espera' "$(texto)"
: >"$TMP/log"; XDG_CACHE_HOME="$TMP" "$BIN/agentes.sh" ir
es ir_salta_al_que_espera "${P[3]}" "$(tmux display -p -t t '#{pane_id}')"
es ir_enfoca_la_terminal 1 "$(grep -c 'hyprctl dispatch.*kitty' "$TMP/log")"

# --- panel de agentes ---
for a in "$TMP/proyecto uno" "$TMP/suelto"; do mkdir -p "$a"; done
git -C "$TMP/proyecto uno" init -q -b 'feat/<b>"x"'; mkdir "$TMP/proyecto uno/src"
lista() { "$BIN/agentes.sh" lista; }
es lista_no_muestra_shells 0 "$(lista | jq '[.[] | select(.pane == "%999")] | length')"
tmux new-window -d -t t: -c "$TMP/proyecto uno/src" "printf 'primera\\nultima linea\\n'; exec sleep 600"
tmux new-window -d -t t: -c "$TMP/suelto" 'sleep 600'
mapfile -t Q < <(tmux list-panes -a -F '#{pane_id}' | tail -2)
for i in 0 1 2 3; do pon "${P[i]}" "" ""; done
pon "${Q[0]}" working Claude; tmux set-option -p -t "${Q[0]}" @agent_since 100; tmux select-pane -t "${Q[0]}" -T 'arregla "<b>'
pon "${Q[1]}" blocked Codex; tmux set-option -p -t "${Q[1]}" @agent_since 200
sleep .3
es lista_por_urgencia 'Codex blocked suelto  200|Claude working proyecto uno feat/<b>"x" 100' "$(lista | jq -r '.[] | "\(.agente) \(.estado) \(.proyecto) \(.rama) \(.desde)"' | paste -sd'|')"
es lista_sin_ruido "" "$(lista 2>&1 >/dev/null)"
es lista_titulo_tal_cual 'arregla "<b>' "$(lista | jq -r '.[1].titulo')"
es ver_ultimas_lineas 'primera|ultima linea' "$("$BIN/agentes.sh" ver "${Q[0]}" | paste -sd'|')"
es ver_solo_panes "2 2" "$("$BIN/agentes.sh" ver 't:0' >/dev/null 2>&1; echo -n "$? "; "$BIN/agentes.sh" ver '%1;x' >/dev/null 2>&1; echo $?)"
XDG_CACHE_HOME="$TMP" "$BIN/agentes.sh" ir "${Q[0]}"; es ir_a_uno "${Q[0]}" "$(tmux display -p -t t '#{pane_id}')"
es ir_a_uno_cerrado 1 "$(XDG_CACHE_HOME="$TMP" "$BIN/agentes.sh" ir %999 >/dev/null 2>&1; echo $?)"
# --- responder desde el panel ---
cat >"$TMP/agente.py" <<'P'
import sys, termios, tty
def tecla():
    antes = termios.tcgetattr(0); tty.setcbreak(0)
    try: return sys.stdin.read(1)
    finally: termios.tcsetattr(0, termios.TCSADRAIN, antes)
limpia = "\033[2J\033[H"
print(limpia + "¿Aplico el cambio?\n❯ 1. Sí\n  2. No", flush=True)
t = tecla()
print(limpia + "elegiste " + t, flush=True)
print("linea [" + input("> ") + "]", flush=True)
input()
P
tmux new-window -d -t t: -x 100 -y 30 "python3 '$TMP/agente.py'" 2>/dev/null || tmux new-window -d -t t: "python3 '$TMP/agente.py'"
A=$(tmux list-panes -a -F '#{pane_id}' | tail -1); pon "$A" blocked Claude; tmux set-option -p -t "$A" @agent_wait 7; sleep .6
ver() { "$BIN/agentes.sh" ver "$A"; }
resp() { "$BIN/agentes.sh" responder "$A" "$@" >/dev/null 2>&1; echo $?; }
menu=$(ver)
es lista_dice_el_turno 7 "$(lista | jq -r --arg p "$A" '.[] | select(.pane == $p) | .turno')"
es responder_otra_espera 3 "$(resp 6 "$menu" 1)"
es responder_otra_pregunta 3 "$(resp 7 "¿Borro todo?" 1)"
es responder_menu_solo_con_numero "4 4 4" "$(resp 7 "$menu" si) $(resp 7 "$menu" 3) $(resp 7 "$menu" '')"
es responder_sin_teclas_de_control "2 2" "$(resp 7 "$menu" $'1\n') $(resp 7 "$menu" $'\e[A')"
pon "$A" working Claude; es responder_solo_si_espera 3 "$(resp 7 "$menu" 1)"; pon "$A" blocked Claude
es responder_nada_llego_antes "$menu" "$(ver)"
es responder_opcion "0 elegiste 1|>" "$(resp 7 "$menu" 1) $(sleep .3; ver | sed 's/ *$//' | paste -sd'|')" # sin Enter de más, que contestaría lo siguiente
raro='-l hola; $(x) "q" ñ'
es responder_texto "0 linea [$raro]" "$(resp 7 "$(ver)" "$raro") $(sleep .3; ver | tail -1)"
tmux kill-pane -t "$A"; es responder_pane_cerrado 3 "$(resp 7 x 1)"
tmux new-window -d -t t: bash; A=$(tmux list-panes -a -F '#{pane_id}' | tail -1); pon "$A" blocked Claude; tmux set-option -p -t "$A" @agent_wait 7; sleep .4
es responder_nunca_a_un_shell 3 "$(resp 7 "$(ver)" 'touch x')"; tmux kill-pane -t "$A"

es lista_sin_tmux '[]' "$(TMUX="$TMP/no-hay,0,0" "$BIN/agentes.sh" lista)"
printf '#!/bin/sh\ncase $1 in list) printf "agent\\nraro/../x\\nroto\\n" ;; shot) [ "$HYPRGHOST" != roto ] && echo png >"$2" ;; esac\n' >"$TMP/bin/hyprghost"; chmod +x "$TMP/bin/hyprghost"
es fantasmas "agent $TMP/hypr-fantasma-agent.png|roto " "$(XDG_RUNTIME_DIR="$TMP" "$BIN/agentes.sh" fantasmas | jq -r '.[] | "\(.nombre) \(.imagen)"' | paste -sd'|')"
rm "$TMP/bin/hyprghost"
es fantasmas_sin_hyprghost '[]' "$(PATH="$TMP/bin:/usr/bin" "$BIN/agentes.sh" fantasmas)"
tmux kill-pane -t "${Q[0]}"; tmux kill-pane -t "${Q[1]}"

# --- bóveda ---
export HOME="$TMP/home"
es boveda_abierta abierta "$(RBW=0 "$BIN/boveda.sh" | jq -r .class)"
es boveda_cerrada cerrada "$(RBW=1 "$BIN/boveda.sh" | jq -r .class)"
: >"$TMP/log"; "$BIN/boveda.sh" bloquear
es boveda_bloquear "rbw lock|pkill -RTMIN+8 -x waybar" "$(paste -sd'|' "$TMP/log")"
for p in bash env jq; do ln -s "$(command -v $p)" "$TMP/sin/$p"; done
es boveda_sin_rbw '""' "$(PATH="$TMP/sin" "$BIN/boveda.sh" | jq -c .text)"

# --- modo Despierto (systemd-inhibit falso: ejecuta la orden que recibe) ---
printf '#!/bin/bash\n[ -z "$NEGADO" ] || exit 1\necho "inhibe $1 $2" >>"$TMP/log"\nwhile [ "${1#--}" != "$1" ]; do shift; done; "$@"\n' >"$TMP/bin/systemd-inhibit"
printf '#!/bin/sh\necho "aviso $1" >>"$TMP/log"\n' >"$TMP/bin/notify-send"
chmod +x "$TMP/bin/"*
sleep 60 & falsa=$! # hace de Hyprland
mkdir -p "$TMP/run/hypr/s"; echo $falsa >"$TMP/run/hypr/s/hyprland.lock"
modo() { XDG_RUNTIME_DIR="$TMP/run" HYPRLAND_INSTANCE_SIGNATURE=s "$BIN/modo.sh" "$@"; }
clase() { modo | jq -r '.class // "-"'; }
: >"$TMP/log"
es modo_apagado - "$(clase)"
modo despierto; es despierto_encendido "despierto" "$(clase)"
es despierto_inhibe "inhibe --what=idle:sleep --who=Despierto|pkill -RTMIN+9 -x waybar" "$(paste -sd'|' "$TMP/log")"
primero=$(cut -d' ' -f1 "$TMP/run/hypr-modo-s"); modo despierto
es despierto_no_se_duplica "despierto 1" "$(clase) $(kill -0 "$primero" 2>/dev/null; echo $?)"
ultimo=$(cut -d' ' -f1 "$TMP/run/hypr-modo-s"); modo no; sleep .2
es despierto_apagado "- vacío" "$(clase) $(pgrep -g "$ultimo" >/dev/null && echo quedan || echo vacío)"
: >"$TMP/log"; NEGADO=1 modo despierto
es despierto_negado_avisa "- 1" "$(clase) $(grep -c '^aviso' "$TMP/log")"
echo "$$ despierto" >"$TMP/run/hypr-modo-s"; modo no # un PID reutilizado no es nuestro
es modo_no_mata_ajenos "- vivo" "$(clase) vivo"
modo despierto; kill $falsa; wait $falsa 2>/dev/null; sleep 1.5
es despierto_acaba_con_la_sesion - "$(clase)"

# --- línea de la pantalla de bloqueo ---
mkdir -p "$TMP/bat/BAT1"; echo 24 >"$TMP/bat/BAT1/capacity"; echo Discharging >"$TMP/bat/BAT1/status"
info() { BATERIAS=${1-$TMP/bat} XDG_RUNTIME_DIR="$TMP/run" HYPRLAND_INSTANCE_SIGNATURE=s "$BIN/bloqueo-info.sh"; }
for i in 0 1 2 3; do pon "${P[i]}" working Claude; done
es info_bateria "󰁹  24 %" "$(info)"
echo Charging >"$TMP/bat/BAT1/status"; es info_cargando "󰂄  24 %" "$(info)"
es info_sin_bateria "" "$(info "$TMP/nada")"
pon "${P[0]}" blocked 'secreto'; pon "${P[1]}" done Codex; pon "${P[2]}" done Codex
es info_agentes_sin_nombres "󰚩   1 espera, 2 terminaron" "$(info "$TMP/nada")"
pon "${P[0]}" working Claude; pon "${P[1]}" working Claude
es info_agente_termino "󰚩   1 terminó" "$(info "$TMP/nada")"
sleep 60 & falsa=$!; echo $falsa >"$TMP/run/hypr/s/hyprland.lock"; modo despierto
es info_modo "󰂄  24 %    󰅶   Despierto    󰚩   1 terminó" "$(info)"
modo no; kill $falsa

# --- configuración ---
es config_valida ok "$(ROOT=$ROOT python3 - 2>&1 <<'PY'
import json, os, re
raiz = os.environ["ROOT"]
texto = open(raiz + "/shell/waybar/config.jsonc").read()
c = json.loads(re.sub(r"(?m)^\s*//.*$", "", texto))
ordenes = 0
for lado in ("left", "center", "right"):
    assert c["modules-" + lado], lado
    for m in c["modules-" + lado]:
        assert m in c, f"{m} sin configurar"
for m, v in c.items():
    if not isinstance(v, dict): continue
    for k, orden in v.items():
        if not (k.startswith("on-") or k == "exec"): continue
        for ruta in re.findall(r"\$ESCRITORIO(/\S+)", orden):
            assert os.access(raiz + ruta, os.X_OK), f"{m}.{k}: {ruta} no se puede ejecutar"
            ordenes += 1
assert ordenes >= 5, ordenes
assert "notificaciones" in c["clock"]["on-click"]
# lo que la barra le pide a la isla tiene que existir
isla = open(raiz + "/shell/quickshell/isla.qml").read()
pedidos = re.findall(r"ipc call isla (\w+)", open(raiz + "/shell/waybar/config-isla.jsonc").read() + open(raiz + "/shell/bin/brillo.sh").read())
assert set(pedidos) == {"controles", "brillo"} and all(f"function {p}(" in isla for p in pedidos), pedidos
especiales = re.findall(r"^    (\w+) = \{", open(raiz + "/shell/especiales.lua").read(), re.M)
assert len(especiales) == 5, especiales
css = open(raiz + "/shell/matugen/waybar.css").read()
# la isla (mako) solo puede tapar el reloj si el hueco lo deja Hyprland
assert c["exclusive"] is False and "{ top = 61," in open(raiz + "/shell/nucleo.lua").read()
simbolos = c["hyprland/workspaces"]["format-icons"]
for e in especiales: # "special" es también un estado de waybar: usa "default"
    assert simbolos.get(e if e != "special" else "default"), f"{e} no tiene icono"
for icono in re.findall(r'url\("(iconos/[^"]+)"\)', css):
    assert os.path.exists(f"{raiz}/shell/waybar/{icono}"), f"falta {icono}"
print("ok")
PY
)"
css=$(HOME="$TMP" matugen color hex '#7173ac' --config "$ROOT/shell/matugen/config.toml" --type scheme-tonal-spot --mode dark >/dev/null 2>&1; cat "$TMP/.cache/hypr-shell/waybar.css" 2>/dev/null)
es css_generado "1 0" "$(grep -c '@define-color primary #' <<<"$css") $(grep -c '{{' <<<"$css")"

es css_valido_para_gtk "" "$(ln -s "$ROOT/shell/waybar/iconos" "$TMP/.cache/hypr-shell/iconos"; NO_AT_BRIDGE=1 python3 - "$TMP/.cache/hypr-shell/waybar.css" 2>&1 <<'PY'
import sys, gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
Gtk.CssProvider().load_from_path(sys.argv[1])
PY
)"

# Si comparten capa, la que arranca después tapa a la otra: el reloj sale cortado y no recibe clics.
# La barra no puede bajar a "bottom": los menús de la bandeja se abrirían detrás de las ventanas.
# En Wayland Qt llama TouchPad a cualquier rueda: sin declararlo, no hace nada
es ruedas_en_wayland 0 "$(grep -hA2 'WheelHandler {' "$ROOT"/shell/quickshell/*.qml | awk '/WheelHandler \{/{n++} /acceptedDevices:.*TouchPad/{n--} END{print n}')"
# Con reunión y canción a la vez la isla se cortaba por los lados: lo que varía de largo se reparte el sitio
es isla_reparte_el_ancho "1 1 1" "$(grep -c 'implicitWidth: .*screen.width' "$ROOT/shell/quickshell/VentanaIsla.qml") $(grep -c 'id: letraReunion;.* width: vReloj.anchoTitulo' "$ROOT/shell/quickshell/VentanaIsla.qml") $(grep -c 'id: letraCancion;.* width: vReloj.anchoCancion' "$ROOT/shell/quickshell/VentanaIsla.qml")"
es menus_sobre_las_ventanas '  "layer": "top", 0' "$(grep -oE '^  "layer": "[a-z]+",' "$ROOT/shell/waybar/config.jsonc") $(grep -cE '^  "layer"' "$ROOT/shell/waybar/config-isla.jsonc")"
es isla_encima_de_la_barra 1 "$(grep -cE 'WlrLayershell.layer: oculta \? WlrLayer.Top : WlrLayer.Overlay' "$ROOT/shell/quickshell/VentanaIsla.qml")"
es isla_tapada_tambien_en_un_especial "2 1" "$(grep -c -e 'w.name === especial.*t.wayland?.fullscreen' -e 'visible: !ventana.oculta' "$ROOT/shell/quickshell/VentanaIsla.qml") $(grep -c '"activespecial", "fullscreen"' "$ROOT/shell/quickshell/isla.qml")"

exit $fails
