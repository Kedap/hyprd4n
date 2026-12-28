#!/usr/bin/env bash
# Agentes de tmux (Claude, Codex, pi) para la barra y la isla.
# El estado lo escribe bin/tmux-agent en cada pane.
# Uso: agentes.sh             imprime el JSON del módulo de la barra; sin texto, lo oculta
#      agentes.sh ir [PANE]   salta a ese agente, o al que más urge, y enfoca la terminal
#      agentes.sh abrir       abre o cierra el panel de la isla
#      agentes.sh lista       JSON de todos, por urgencia
#      agentes.sh ver PANE    sus últimas líneas
#      agentes.sh responder PANE TURNO PREGUNTA TEXTO   le escribe a un agente que espera
#                             TURNO y PREGUNTA son lo que se estaba viendo: si cambió, no envía (sale con 3)
#      agentes.sh fantasmas   JSON de los escritorios de hyprghost abiertos, con una captura
#      agentes.sh mostrar ESCRITORIO   lo enseña o lo esconde
aqui=$(dirname "$(readlink -f "$0")")
agente="$aqui/../../bin/tmux-agent"
orden=${1:-}
es_pane() { [[ ${1:-} =~ ^%[0-9]+$ ]] || { echo "agentes.sh: pane no válido" >&2; exit 2; }; }
ultimas() { # PANE CUÁNTAS, sin las líneas vacías del final, que son la pantalla sin usar
  tmux capture-pane -p -t "$1" 2>/dev/null | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}' | tail -n "$2"
}
no() { echo "$2"; exit "$1"; }
vive() { tmux list-panes -a -F '#{pane_id}' 2>/dev/null | grep -qxF -- "$1"; }

case $orden in
  ir)
    if [ $# -gt 1 ]; then es_pane "$2"; vive "$2" || exit 1; "$agente" ir "$2"; else "$agente" next; fi
    exec hyprctl dispatch 'hl.dsp.focus({ window = "class:^(kitty)$" })' >/dev/null ;;

  abrir)
    timeout 2 quickshell -p "$aqui/../quickshell/isla.qml" ipc call isla agentes >/dev/null 2>&1 ||
      notify-send 'Agentes' 'El panel necesita la isla: shell/bin/isla.sh si' ;;

  lista)
    # El título va al final: es lo único que escribe el agente y puede traer cualquier cosa
    tmux list-panes -a -F $'#{pane_id}\t#{@agent_pane_state}\t#{@agent_since}\t#{pane_current_command}\t#{@agent_name}\t#{pane_current_path}\t#{@agent_wait}\t#{pane_title}' 2>/dev/null |
      while IFS= read -r linea; do
        mapfile -t c < <(tr '\t' '\n' <<<"$linea") # con IFS=tab, read se come los campos vacíos
        estado=${c[1]} nombre=${c[4]} ruta=${c[5]}
        case ${c[3]} in bash | fish | zsh | sh) continue ;; esac # el agente murió sin avisar
        if [ -z "$estado" ]; then
          case ${c[3]} in claude) nombre=Claude ;; codex) nombre=Codex ;; *) continue ;; esac
        fi
        raiz=$(git -C "$ruta" rev-parse --show-toplevel 2>/dev/null)
        rama=$(git -C "$ruta" symbolic-ref --short -q HEAD 2>/dev/null || git -C "$ruta" rev-parse --short HEAD 2>/dev/null)
        jq -nc --arg pane "${c[0]}" --arg estado "${estado:-idle}" --arg desde "${c[2]}" --arg agente "${nombre:-Agente}" \
          --arg proyecto "$(basename "${raiz:-$ruta}")" --arg rama "$rama" --arg titulo "${c[*]:7}" --arg turno "${c[6]}" \
          '$ARGS.named | .desde |= (tonumber? // 0)'
      done |
      jq -sc '{ blocked: 0, done: 1, working: 2 } as $orden | sort_by([$orden[.estado] // 3, -.desde])' ;;

  ver)
    es_pane "${2:-}"
    ultimas "$2" 12 ;;

  responder)
    es_pane "${2:-}"
    pane=$2 turno=${3:-} pregunta=${4:-} texto=${5:-}
    [[ $texto != *[[:cntrl:]]* ]] || no 2 'No se pueden enviar teclas especiales'
    IFS=$'\t' read -r estado ahora programa modo < <(tmux display -p -t "$pane" $'#{@agent_pane_state}\t#{@agent_wait}\t#{pane_current_command}\t#{pane_in_mode}' 2>/dev/null)
    # Si el agente murió, lo que se escriba sería una orden para el shell
    case $programa in '' | bash | fish | zsh | sh) no 3 'Ese agente ya no está' ;; esac
    [ "$estado" = blocked ] && [ "$ahora" = "$turno" ] || no 3 'Ya no espera esa respuesta'
    antes=$(ultimas "$pane" 12)
    [ "$antes" = "$pregunta" ] || no 3 'La pregunta cambió: léela y vuelve a enviar'
    [ "$modo" = 0 ] || tmux send-keys -t "$pane" -X cancel

    # Con un menú abierto, un texto con Enter aceptaría la opción marcada, sea la que sea
    menu=$(ultimas "$pane" 24)
    if grep -qE '^[[:space:]│|]*[❯›>][[:space:]]*[0-9]\.[[:space:]]' <<<"$menu"; then
      [[ $texto =~ ^[1-9]$ ]] && grep -qE "^[[:space:]│|❯›>]*$texto\.[[:space:]]" <<<"$menu" || no 4 'Responde con el número de una opción'
      # El número ya elige; un Enter de más contestaría lo que venga después
      tmux send-keys -t "$pane" -l -- "$texto"
      for _ in {1..10}; do sleep .1; [ "$(ultimas "$pane" 12)" = "$antes" ] || exit 0; done
      no 5 'El menú sigue ahí: entra a la terminal'
    fi
    [ -n "$texto" ] || no 4 'Escribe una respuesta'
    tmux send-keys -t "$pane" -l -- "$texto" && sleep .2 && tmux send-keys -t "$pane" Enter ;; # juntos, algunos lo toman por texto pegado

  fantasmas)
    if ! command -v hyprghost >/dev/null; then echo '[]'; exit; fi
    hyprghost list 2>/dev/null | grep -xE '[A-Za-z0-9_-]{1,64}' | while read -r nombre; do
      imagen="${XDG_RUNTIME_DIR:-/tmp}/hypr-fantasma-$nombre.png"
      HYPRGHOST=$nombre timeout 4 hyprghost shot "$imagen" </dev/null >/dev/null 2>&1 || imagen=''
      jq -nc --arg nombre "$nombre" --arg imagen "$imagen" '$ARGS.named'
    done | jq -sc . ;;

  mostrar)
    [[ ${2:-} =~ ^[A-Za-z0-9_-]{1,64}$ ]] || exit 2
    HYPRGHOST=$2 exec hyprghost show "$2" >/dev/null ;;

  '')
    tmux list-panes -a -F '#{@agent_pane_state} #{@agent_name}' 2>/dev/null |
      jq -Rnc '[inputs | select(startswith("blocked ")) | ltrimstr("blocked ") | @html] |
        { text: (if length == 0 then "" elif length == 1 then "\(.[0]) espera" else "\(length) esperan" end),
          tooltip: join("\n"), class: "espera" }' ;;

  *) echo 'uso: agentes.sh [ir [PANE] | abrir | lista | ver PANE | responder PANE TURNO PREGUNTA TEXTO | fantasmas | mostrar ESCRITORIO]' >&2; exit 2 ;;
esac
