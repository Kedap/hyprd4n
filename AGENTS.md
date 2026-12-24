# Guía para agentes

Para quien instala, adapta o modifica hyprd4n en nombre de una persona. El detalle de cada
pieza está en `README.md`; no lo repitas de memoria, léelo.

## Antes de instalar, pregunta

1. **¿Todo o unas partes?** Las opciones están en «Instalar» del README.
2. **¿Lab o lite?** El lab lleva la isla y más animaciones; la lite gasta menos memoria.
3. **¿Qué teclado usa?** El repo viene en `latam` con variante `dvorak`: con otro teclado, sin
   cambiarlo, la persona escribiría otras letras, también su contraseña.
4. **¿Qué apps usa?** Navegador, correo, música y editor.

Comprueba tú: distribución (solo Fedora y las derivadas de Arch), versión de Hyprland (0.55 o
posterior, con config en Lua) y si ya hay algo en las rutas que vas a escribir.

## Lo que es de su dueño y hay que adaptar

| Qué | Dónde |
| --- | --- |
| Distribución del teclado y excepciones por teclado | `comun/teclado.lua`, `shell/lite.lua` |
| Atajos; el foco con D/R/T/N es para Dvorak (en QWERTY, H/J/K/L choca con Super+H y Super+L) | `comun/atajos.lua` |
| Apps de comunicación, música y monitor | `shell/especiales.lua` (en caelestia, `caelestia/cli.json`) |
| Navegador, editor, archivos | `acciones` en `shell/nucleo.lua` |
| Carpeta de proyectos (`~/Documentos/repos`) | `comun/rofi/proyectos.sh` |

Las pruebas comprueban varios de esos valores. Si cambias uno a propósito, actualiza su prueba.

## Reglas

- No toques `~/.config/hypr`: las sesiones lab y lite son aparte y así se puede volver atrás.
- `shell/instalar.sh` pide `sudo` y, en Fedora, activa un COPR de un particular. Explícalo y deja
  que la persona escriba su contraseña y confirme.
- Correo, servidor de Bitwarden, tema de ntfy y apodos de WhatsApp van en su config local, nunca
  en el repo. No leas su bóveda ni sus chats.
- No bloquees, suspendas ni cierres su sesión para probar.
- Los scripts escriben en `~/.cache/hypr-shell` y `~/.config/hypr-shell`. Para probar sin cambiar
  sus colores, usa un `HOME` temporal **en cada orden**.

## Comprobar

```sh
for p in lab lite; do Hyprland --verify-config --config "$PWD/shell/$p.lua" | tail -1; done   # config ok
for t in tests/*.test.sh; do bash "$t" >/dev/null || echo "falla $t"; done
for t in tests/*.test.lua; do lua "$t" >/dev/null || echo "falla $t"; done
for t in tests/*.test.py; do /usr/bin/python3 "$t" >/dev/null || echo "falla $t"; done
```

Para ver cómo queda sin quitarle la pantalla a nadie, usa
[hyprghost](https://github.com/Kedap/hyprghost): `hyprghost open --config "$PWD/shell/lab.lua"`.

## Si modificas el código

- Comentarios, mensajes y nombres en español. Cambia lo mínimo y añade una prueba en `tests/`.
- Los atajos se declaran una sola vez, en `comun/atajos.lua`; cada perfil les da su acción.
- Cada archivo encuentra el repo por su propia ubicación: no escribas rutas absolutas.
- Lo que falte instalado no debe impedir que arranque la sesión.
