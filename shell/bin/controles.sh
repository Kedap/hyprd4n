#!/usr/bin/env bash
# Lo que muestra y cambia el centro de control de la isla. Volumen, salida y brillo van aparte.
# Uso: controles.sh estado      JSON; null es que este equipo no lo tiene, y la isla no lo dibuja
#      controles.sh alternar wifi|bluetooth|nocturna|mochila
#      controles.sh energia PERFIL
#      controles.sh fondo IMAGEN   una de ~/Wallpapers
aqui=$(dirname "$(readlink -f "$0")")
fondos="$HOME/Wallpapers"
hay() { command -v "$1" >/dev/null; }

wifi() { # true, false o null
  hay nmcli && nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | grep '^wifi:' >/dev/null || { echo null; return; }
  if [ "$(nmcli -t -f WIFI g)" = enabled ]; then echo true; else echo false; fi
}
bluetooth() {
  hay bluetoothctl || { echo null; return; }
  case $(timeout 2 bluetoothctl show 2>/dev/null | grep 'Powered:') in *yes) echo true ;; *no) echo false ;; *) echo null ;; esac
}
nocturna() {
  hay gammastep || { echo null; return; }
  if pgrep -u "$UID" -x gammastep >/dev/null; then echo true; else echo false; fi
}
mochila() {
  [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || { echo null; return; }
  "$aqui/modo.sh" | jq '.class == "mochila"'
}
perfiles=(org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles)
energia() { # PROPIEDAD
  hay busctl && busctl --system --timeout=2 get-property "${perfiles[@]}" "$1" 2>/dev/null
}

case "${1:-}" in
  estado)
    hora=$(date +%H) periodo=nocturno # como comun/wallpaper.fish
    if [ "$((10#$hora))" -ge 8 ] && [ "$((10#$hora))" -lt 18 ]; then periodo=diurno; fi
    carpeta="$fondos/$periodo"; [ -d "$carpeta" ] || carpeta=$fondos
    jq -nc --argjson wifi "$(wifi)" --argjson bluetooth "$(bluetooth)" --argjson nocturna "$(nocturna)" --argjson mochila "$(mochila)" \
      --arg red "$(hay nmcli && nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | sed -n 's/^wifi:connected:\(.*\)$/\1/p' | head -n 1 | sed 's/\\\(.\)/\1/g')" \
      --arg activo "$(energia ActiveProfile | cut -d'"' -f2)" --arg todos "$(energia Profiles)" \
      --arg fondo "$(readlink -f "$HOME/.cache/hypr-shell/fondo" 2>/dev/null)" \
      --arg fondos "$(find -L "$carpeta" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort)" \
      '{ $wifi, $red, $bluetooth, $nocturna, $mochila, $fondo,
         energia: (if $activo == "" then null else $activo end),
         perfiles: (if $activo == "" then [] else [$todos | scan("\"Profile\" s \"([a-z-]+)\"")[0]] end),
         fondos: ($fondos | split("\n") | map(select(. != ""))) }' ;;

  alternar)
    case "${2:-}" in
      wifi) if [ "$(wifi)" = true ]; then nmcli radio wifi off; else nmcli radio wifi on; fi ;;
      bluetooth)
        if [ "$(bluetooth)" = true ]; then bluetoothctl power off
        else rfkill unblock bluetooth 2>/dev/null; bluetoothctl power on; fi >/dev/null ;;
      nocturna)
        if [ "$(nocturna)" = true ]; then pkill -u "$UID" -x gammastep
        else setsid gammastep >/dev/null 2>&1 & fi ;;
      # El mismo camino que el menú de sesión: revisa, avisa de lo que falte y bloquea
      mochila) if [ "$(mochila)" = true ]; then "$aqui/modo.sh" no; else "$aqui/../../comun/rofi/sesion.sh" Mochila; fi ;;
      *) echo 'uso: controles.sh alternar wifi|bluetooth|nocturna|mochila' >&2; exit 2 ;;
    esac ;;

  energia)
    [[ ${2:-} =~ ^[a-z-]+$ ]] || exit 2
    busctl --system set-property "${perfiles[@]}" ActiveProfile s "$2" ;;

  fondo)
    # readlink en los dos lados: diurno y nocturno suelen ser enlaces a dotfiles
    imagen=$(readlink -e -- "${2:-}") || exit 2
    for base in "$fondos" "$fondos/diurno" "$fondos/nocturno"; do
      if [[ $imagen == "$(readlink -f "$base")"/* ]]; then exec "$aqui/fondo.sh" "$imagen"; fi
    done
    echo "controles.sh: el fondo tiene que estar en $fondos" >&2; exit 2 ;;

  *) echo 'uso: controles.sh estado | alternar QUÉ | energia PERFIL | fondo IMAGEN' >&2; exit 2 ;;
esac
