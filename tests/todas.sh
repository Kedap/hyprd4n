#!/usr/bin/env bash
# Corre todas las pruebas, cada una con su propio HOME. Ninguna toca tu sesión.
# Uso: tests/todas.sh [archivo...]
cd "$(dirname "$(readlink -f "$0")")/.." || exit 1
una() {
  local casa salida orden=bash
  case $1 in *.lua) orden=lua ;; *.py) orden=/usr/bin/python3 ;; esac
  casa=$(mktemp -d); salida=$(mktemp)
  if env -u TMUX -u TMUX_PANE -u XDG_CONFIG_HOME -u XDG_CACHE_HOME HOME="$casa" "$orden" "$1" >"$salida" 2>&1; then echo "bien  $1"
  else echo "MAL   $1"; cat "$salida"; rm -rf "$casa" "$salida"; return 1; fi
  rm -rf "$casa" "$salida"
}
export -f una
[ $# -gt 0 ] || set -- tests/*.test.*
# Pocas a la vez: varias miden tiempos
printf '%s\0' "$@" | xargs -0 -P 3 -I{} bash -c 'una "$1"' _ {}
