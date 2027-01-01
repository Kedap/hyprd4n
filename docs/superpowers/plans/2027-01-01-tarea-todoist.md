# Plan: tareas de Todoist desde rofi

> **Para agentes:** se ejecuta con superpowers:executing-plans, en una sola tarea.

**Meta:** Super+Shift+T abre un cuadro y manda la tarea a Todoist.
**Arquitectura:** un modo más de `menu.sh`; `tarea.sh` usa rofi, `curl`, `jq` y `secret-tool`.
**Diseño:** `docs/superpowers/specs/2027-01-01-tarea-todoist-design.md`

## Restricciones

- `POST https://api.todoist.com/api/v1/tasks/quick` con `{text, auto_reminder: true}`.
- El token no aparece en argumentos, avisos ni archivos. Llavero: `servicio hyprd4n-todoist`.
- Textos en español; sin rutas absolutas; las pruebas no usan red ni el llavero real.

## Qué vigilar (cada punto lleva prueba)

1. Se corta la espera: avisa de que pudo crearse y conserva el texto.
2. Token rechazado: lo pide otra vez y conserva el texto.
3. Comillas, `&`, `<` y tildes llegan intactos y no rompen el aviso.
4. Fecha sin hora: el aviso dice que no sonará.
5. Token pegado con espacios o con caracteres raros: se limpia o se rechaza.

## Tarea 1: el modo `tarea`

**Archivos:** crear `comun/rofi/tarea.sh`, `comun/rofi/tarea.rasi`, `tests/tarea.test.sh`; modificar
`comun/rofi/menu.sh`, `comun/atajos.lua`, `shell/nucleo.lua`, `caelestia/hypr-user.lua`,
`tests/atajos.test.lua`, `README.md`.

- [x] Escribir `tests/tarea.test.sh` y comprobar en `atajos.test.lua` que `tarea` es `SUPER + SHIFT + T`
      y que caelestia la registra.
- [x] `tests/todas.sh tests/tarea.test.sh tests/atajos.test.lua` → MAL en las dos.
- [x] Implementar el modo, la tecla y la acción en los tres perfiles.
- [x] Las mismas pruebas → bien. Después `tests/todas.sh` y `Hyprland --verify-config` en lab y lite.
- [x] Documentar la tecla, el modo y el token en `README.md`.
- [x] Ver el cuadro en hyprghost.
