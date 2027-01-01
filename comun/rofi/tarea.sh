#!/usr/bin/env bash
# Agrega una tarea a Todoist, que entiende "Revisar PR mañana 9am #codefy @etiqueta p1".
# El token se pide la primera vez y queda en el llavero, nunca en el repo.
set -euo pipefail
AQUI=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
source "$AQUI/comun.sh"
preparar_colores

API=https://api.todoist.com/api/v1
DUDA="pudo crearse: revísalo en Todoist antes de repetirla"

preguntar() { # ARGS...: lo escrito, sin espacios en las puntas; sale si se cancela o se cambia de modo
  local t rc=0
  t=$(rofi -dmenu -format f -theme "$AQUI/tarea.rasi" "$@" </dev/null) || rc=$?
  if [ $rc -ne 0 ]; then return $rc; fi
  sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' <<<"$t"
}

pedir_token() {
  local ayuda="Pega tu token de Todoist: Ajustes → Integraciones → Desarrollador" t
  while :; do
    t=$(preguntar -p "Token de Todoist" -password -theme-str 'entry { placeholder: "Token"; }' -mesg "$ayuda") || exit $?
    # Va dentro de una configuración de curl: nada de comillas ni saltos
    if [[ $t =~ ^[A-Za-z0-9._-]+$ ]]; then break; fi
    ayuda="<b>Eso no parece un token.</b> Está en Ajustes → Integraciones → Desarrollador"
  done
  if ! printf %s "$t" | secret-tool store --label="Todoist (hyprd4n)" servicio hyprd4n-todoist; then
    notify-send -u critical -a Todoist "Todoist" "No se pudo guardar el token en el llavero" || true
    exit 1
  fi
  token=$t
}

# El token va por stdin: en los argumentos lo vería cualquier proceso
llamar() { curl -sS --connect-timeout 5 --max-time 15 --config - "$@" <<<"header = \"Authorization: Bearer $token\""; }

respuesta=$(mktemp)
trap 'rm -f "$respuesta"' EXIT
token=$(secret-tool lookup servicio hyprd4n-todoist) || token=""
if [ -z "$token" ]; then pedir_token; fi

texto="" queja=""
while :; do
  mensaje='<b>Enter</b> agrega · #proyecto @etiqueta p1'
  if [ -n "$queja" ]; then mensaje="<b>$queja</b>"; fi
  texto=$(preguntar -p Tarea -filter "$texto" -mesg "$mensaje") || exit $?
  if [ -z "$texto" ]; then exit 0; fi

  rc=0
  http=$(llamar -o "$respuesta" -w '%{http_code}' -H 'Content-Type: application/json' \
    --data-binary @<(printf %s "$texto" | jq -Rs '{text: ., auto_reminder: true}') "$API/tasks/quick") || rc=$?
  case $rc:$http in
    0:200) break ;;
    0:401 | 0:403) pedir_token; queja="Token guardado: Enter para agregarla" ;;
    0:400) queja="Todoist no aceptó la tarea (400)" ;;
    0:*) queja="Todoist falló ($http) y $DUDA" ;;
    5:* | 6:* | 7:*) queja="Sin conexión con Todoist: no se agregó" ;;
    *) queja="Se cortó la conexión y $DUDA" ;;
  esac
done

# La tarea ya existe: si algo de aquí falla, solo se pierde detalle del aviso
titulo=$(jq -r '.content // ""' "$respuesta") || titulo=$texto
fecha=$(jq -r '.due.date // ""' "$respuesta") || fecha=""
id=$(jq -r '.project_id // ""' "$respuesta") || id=""
proyecto=""
if [[ $id =~ ^[A-Za-z0-9]+$ ]]; then proyecto=$(llamar "$API/projects/$id" | jq -r '.name // ""') || proyecto=""; fi

nota="" cuando="Sin fecha: no sonará"
if [ -n "$fecha" ]; then
  dias=(domingo lunes martes miércoles jueves viernes sábado)
  cuando="${dias[$(date -d "$fecha" +%w)]} $(date -d "$fecha" +%-d/%m/%Y)" || cuando=$fecha
  if [[ $fecha == *T* ]]; then cuando+=$(date -d "$fecha" +', %H:%M') || true; else nota=$'\nSin hora: no sonará'; fi
fi
notify-send -a Todoist "Tarea agregada" "$(escapar <<<"$titulo")
$cuando${proyecto:+ · $(escapar <<<"$proyecto")}$nota" || true
