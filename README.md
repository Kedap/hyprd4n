<div align="center">

# hyprd4n

**Un escritorio de Hyprland con alma de Pac-Man.**<br>
Barra, isla, menús, avisos y bloqueo que toman los colores de tu fondo.

![Reproductor con carátula, onda y letra, sobre el escritorio](docs/img/musica.webp)

[Qué trae](#qué-trae) · [Instalar](#instalar) · [Con tu agente](#que-lo-instale-tu-agente) · [Atajos](#teclado-y-atajos) · [Todo lo demás](#perfiles)

</div>

| | |
| :---: | :---: |
| ![Tres ventanas en mosaico bajo la barra](docs/img/ventanas.webp) | ![Pantalla de bloqueo con reloj, formas y reproductor](docs/img/bloqueo.webp) |
| Pac-Man es donde estás; los fantasmas, donde tienes ventanas | Cada letra de la contraseña entra como una forma distinta |
| ![Menú que completa la frase de una reunión](docs/img/agenda.webp) | ![Buscador de emoji en español](docs/img/emoji.webp) |
| Una reunión se agenda rellenando una frase | Emoji en español, con o sin tildes |

## Qué trae

<img align="right" width="340" src="docs/img/isla.webp" alt="La isla: reproductor con letra y un aviso debajo">

- **Isla**: el reloj se transforma en reproductor con letra sincronizada, avisos, volumen y brillo.
- **Barra**: Pac-Man y los fantasmas marcan tus espacios de trabajo.
- **Menús de rofi**: apps, proyectos, calculadora, emoji, Bitwarden, portapapeles, capturas, sesión, chats de WhatsApp, agenda y tareas de Todoist.
- **Material You**: cambias el fondo y cambian la barra, los menús, los bordes y el bloqueo.
- **Agentes**: avisa cuando Claude Code, Codex o pi te esperan o terminan, también en el teléfono.
- **Mochila**: la laptop sigue trabajando con la tapa cerrada, y se cuida de la batería y el calor.

<br clear="right">

![La misma barra con dos fondos distintos](docs/img/barra.webp)

## Instalar

Funciona en **Fedora** y en **Arch o derivadas**, con Hyprland 0.55 o posterior.

> [!IMPORTANT]
> Es mi configuración personal: viene con teclado **latam Dvorak** y mis apps. Antes de entrar,
> cambia el teclado en `comun/teclado.lua`. [`AGENTS.md`](AGENTS.md) lista todo lo que conviene adaptar.

### Todo

```sh
git clone https://github.com/Kedap/hyprd4n ~/Documentos/repos/hyprd4n
cd ~/Documentos/repos/hyprd4n
shell/instalar.sh lab    # o lite, más ligera
```

Añade una sesión aparte en la pantalla de inicio y no toca tu `~/.config/hypr`. Los detalles están en
[Lab y lite](#lab-y-lite).

### Solo unas partes

Clona el repo, instala los programas de cada pieza y saca los colores de tu fondo, **que también lo cambia**:

```sh
shell/bin/fondo.sh ~/Imágenes/mi-fondo.jpg      # necesita matugen, swaybg e imagemagick
export HYPR_ESQUEMA=~/.cache/hypr-shell/esquema.json HYPR_PERFIL=lab
```

Pon esas dos variables también en tu configuración de Hyprland.

| Quieres | Orden | Necesita |
| --- | --- | --- |
| Los menús | `comun/rofi/menu.sh apps` (o [cualquier otro](#menús-de-rofi)) | `rofi`, `jq`, `python-gobject` y lo de cada menú |
| La barra con isla | `shell/bin/isla.sh si` (cierra la barra y los avisos de esa sesión) | `waybar`, `quickshell` |
| La barra sin isla | `shell/bin/isla.sh no` | `waybar`, `mako` |
| El bloqueo | `shell/bin/bloquear.sh` | `hyprlock`; con las formas, `quickshell` y `qt6-m3shapes` |
| Avisos de agentes en tmux | `bin/tmux-agent` ([preparación](#mochila)) | `tmux`; para verlos en la barra, la nuestra |
| Extras para [caelestia](https://github.com/caelestia-dots/caelestia) | `caelestia/instalar.sh` | caelestia y `rofi` |

### Que lo instale tu agente

Dale esto a Claude Code, Codex o el que uses. [`AGENTS.md`](AGENTS.md) le dice qué preguntarte, qué
adaptar y cómo comprobarlo:

```text
Instala hyprd4n (https://github.com/Kedap/hyprd4n) en mi equipo. Clónalo, lee su AGENTS.md y
pregúntame si quiero todo o solo unas partes, qué teclado uso y qué apps, antes de cambiar nada.
```

## Perfiles

| Perfil | Dónde | Qué es |
| --- | --- | --- |
| caelestia | CachyOS (laptop y escritorio) | caelestia tal cual, extendido solo por sus archivos de usuario |
| lab | sesión SDDM aparte en CachyOS | espacio libre para explorar |
| lite | sesión aparte en GDM, Fedora (laptop y PC del trabajo) | el código del lab sin blur, sin isla y con animaciones cortas |

- `comun/`: lo compartido por los tres perfiles (tabla de atajos `atajos.lua`, `teclado.lua`, rofi, wallpaper).
- `shell/`: el escritorio del lab y la lite (Hyprland, barra, notificaciones, bloqueo, colores).
- `sesiones/`: las entradas del lab y la lite para la pantalla de inicio.
- `bin/`: `tmux-agent` (estado de los agentes y avisos al teléfono) y `mochila-mode`.
- `caelestia/`: `hypr-user.lua`, `hypr-vars.lua`, `shell.json` y `cli.json` (qué abren comunicación y música), que caelestia lee desde `~/.config/caelestia/`.

Cada copia usa sus propios archivos, así que puedes clonar el repo donde quieras (en una ruta sin espacios).

El diseño y sus planes están en `docs/superpowers/`. Son de cuando vivía dentro de
[dotfiles](https://github.com/Kedap/dotfiles) y usan aquellas rutas (`hypr/…`).

## Instalar el perfil caelestia

```sh
caelestia/instalar.sh
hyprctl reload && hyprctl configerrors
```

El instalador enlaza los cuatro archivos en `~/.config/caelestia/`. Si ya había un
archivo real, lo renombra a `<archivo>.respaldo-FECHA`. Correrlo otra vez no
cambia nada.

## Teclado y atajos

Hyprland usa `latam` con variante `dvorak`. Los teclados que ya hacen Dvorak en
su firmware necesitan una excepción, o escribirían Dvorak dos veces: al instalar
en otra máquina, busca su nombre con `hyprctl devices` y agrégalo a la lista de
`comun/teclado.lua`.

| Atajo | Acción |
| --- | --- |
| Super+D/R/T/N | foco ← ↓ ↑ → |
| Ctrl+Super+D/R/T/N | mover la ventana ← ↓ ↑ → |
| Super+Return | terminal |
| Super+Shift+D | comunicación |
| Super+Shift+R | tareas |
| Super+Shift+N | panel lateral |
| Super+B | Bitwarden |
| Super+H | lanzador |
| Super+G | chats de WhatsApp |
| Super+A | agendar una reunión |
| Super+Shift+T | agregar una tarea a Todoist |
| Super+O | centro de control, con el panel de agentes (necesita la isla) |

## Menús de rofi

`comun/rofi/menu.sh MODO` abre un modo. Un clic en un icono del riel cambia a ese
modo; con el teclado, **Ctrl+1…6** va directo (apps, proyectos, calculadora, emoji,
Bitwarden, portapapeles) y **Ctrl+Tab** / **Ctrl+Shift+Tab** pasa al siguiente o al
anterior. En todos, Escape cierra. Enter sin resultados no hace nada, salvo en `whatsapp`, que busca el nombre.

| Modo | Enter o clic |
| --- | --- |
| `apps` | abre la app; las que más usas salen primero |
| `proyectos` | abre el repo en su sesión de tmux; si es nueva, con tres paneles (grande, abajo y columna derecha) |
| `calc` | calcula; Enter otra vez copia el resultado |
| `emoji` | lo copia y lo escribe (busca en español, con o sin tildes); flechas o Ctrl+d/r/t/n para moverse |
| `bitwarden` | copia la contraseña |
| `whatsapp` (Super+G) | abre el chat, con el cursor en el mensaje; Alt+A le pone un apodo |
| `agenda` (Super+A) | frase con huecos «Junta con Ana mañana a las 12pm por 1 hora»: Tab y Enter pasan de hueco y Shift+Tab regresa; un hueco vacío toma lo que muestra, que es lo que más usas. Añade el enlace copiado (Alt+E lo quita) y la abre en Thunderbird para guardarla |
| `tarea` (Super+Shift+T) | la manda a Todoist, que entiende «Revisar PR mañana 9am #codefy @etiqueta p1» en el idioma de tu cuenta. El aviso dice cómo quedó; solo suenan las que tienen hora. La primera vez pide el token (Ajustes → Integraciones → Desarrollador) y lo guarda en el llavero con `secret-tool`, de `libsecret` |
| `portapapeles` | pega la entrada, sea texto o imagen, con vista previa; Alt+D la borra |
| `sesion` | bloquear, suspender, Despierto (lab y lite), salir, reiniciar o apagar; los tres últimos piden confirmación |
| `captura` (Print) | una tecla por opción: `a` área, `v` ventana, `p` esta pantalla, `e` todo el escritorio, `r` repetir la última área; `d` dibujar sobre un área, `u` sobre la última captura; `g` grabar un área, `t` esta pantalla, `s` con sonido |
| `notificaciones` | historial (solo con mako; el lab usa la isla) |

Las capturas se copian y se guardan en `Imágenes/Capturas de pantalla`. Al elegir
un área, un clic sin arrastrar toma la ventana de debajo.

Para dibujar se abre [Satty](https://github.com/gabm/Satty), y sin él el menú no lo ofrece. Enter
copia el dibujo, lo guarda junto a la captura (`…_dibujo.png`) y cierra; Escape cierra sin
guardarlo. Teclas: `z` flecha, `r` rectángulo, `e` elipse, `p` lápiz, `h` resaltador, `t` texto,
`m` números, `u` desenfocar y `Shift+X` tapar en negro, mejor para datos privados. En Fedora,
Satty está en el repositorio Terra, de terceros.

Las grabaciones van a `Vídeos/Grabaciones` y, al terminar, el archivo queda copiado para
pegarlo en un chat. Se terminan con Print y `g`, o con un clic en el punto rojo de la barra
(lab y lite). Necesitan `gpu-screen-recorder`. Sin él, el menú no las ofrece.

Necesitan además `python-gobject`, `libqalculate`, `cliphist`, `wtype`,
`grim`, `slurp` e `hyprpicker`. Los iconos de
las apps son [Tela](https://github.com/vinceliuice/Tela-icon-theme) (`Tela-dark`).
Los nombres de los emoji vienen de Unicode CLDR (`comun/rofi/emoji.LICENSE`).

## Bitwarden (Super+B)

En Lite y Lab, **Super+B** abre la bóveda. También puedes abrir el lanzador
con **Super+H** y pulsar **Ctrl+5** o buscar **Bitwarden**.
La sintaxis `>` pertenece al lanzador de Caelestia.

Con rofi-rbw 1.7 usa rbw y rbw-agent 1.15 o posteriores. Si el paquete de
Fedora x86_64 es anterior, el instalador descarga la versión 1.15 oficial,
verifica su SHA-256 y la instala en `~/.local/bin` si no hay otra copia local.

```sh
sudo pacman -S rofi rbw rofi-rbw wtype wl-clipboard jq pinentry
rbw config set email TU_CORREO
rbw config set base_url https://TU_SERVIDOR
rbw config set lock_timeout 900
rbw config set pinentry pinentry-gnome3
rbw login && rbw sync
```

El correo y el servidor quedan solo en la config local de rbw; no se versionan.

| Tecla | Hace |
| --- | --- |
| Enter | copia la contraseña; se borra a los 30 s y no entra en cliphist |
| Alt+Enter | escribe usuario, Tab y contraseña |
| Clic en una fila | lo mismo que Enter; un clic fuera cierra |
| Alt+1 / Alt+2 / Alt+3 | escribe usuario / contraseña / TOTP |
| Alt+S | sincroniza con el servidor |
| Ctrl+R / Ctrl+T | baja / sube en la lista |

Si la entrada tiene TOTP, al escribir la contraseña rofi-rbw copia el código al
portapapeles, para pegarlo en el paso siguiente.

## Lanzador de caelestia

En el lanzador (Super+H), `>` lista las acciones: Bitwarden, Proyectos,
Bloquear bóveda y las de caelestia. `launcher.actions` **reemplaza** la lista de
fábrica, por eso `shell.json` incluye también las 13 originales (caelestia-shell
2.6.0). Si una actualización agrega acciones nuevas, hay que copiarlas aquí. Los
`\u0001` de los nombres son las marcas de traducción de caelestia.

Los ajustes que cambies desde la interfaz de caelestia se guardan en este
`shell.json` a través del enlace y aparecerán en `git diff`.

### Pac-Man en los espacios de trabajo (opcional, apagado)

Para activarlo, agrega esto a `shell.json`: Pac-Man en el espacio activo,
fantasma en los ocupados y bolita en los vacíos.

```json
"bar": { "workspaces": {
  "label": "●",
  "occupiedLabel": "\udb80\udea0",
  "activeLabel": "\udb82\udfaf"
} }
```

## Volver atrás

```sh
caelestia/instalar.sh --deshacer
hyprctl reload
```

Quita los enlaces y restaura el respaldo más reciente de cada archivo.

## Lab y lite

Sesiones aparte: no tocan `~/.config/hypr`, ni caelestia ni ML4W. Si algo se rompe,
vuelves a la sesión de antes desde la pantalla de inicio.

### Instalar

```sh
git clone https://github.com/Kedap/hyprd4n ~/Documentos/repos/hyprd4n
cd ~/Documentos/repos/hyprd4n
shell/instalar.sh lite   # o lab
```

El instalador añade los paquetes y las fuentes Google Sans Flex y CaskaydiaCove Nerd Font.
Verifica la configuración Lua antes de registrar la sesión. En GDM, cierra sesión,
selecciona tu usuario y abre el engrane para elegir **Hyprland (lite)**. La opción
**Hyprland** sigue usando tu configuración habitual. Conserva el repositorio en
su ruta porque la entrada carga `shell/lite.lua` directamente.

Para quitar solo la entrada lite, ejecuta
`sudo rm /usr/local/share/wayland-sessions/hyprland-lite.desktop`.

- En **Fedora 44 y 45** se usa el COPR `lionheartp/Hyprland`, mantenido por un particular.
  El instalador pide también `gpu-screen-recorder`, `satty` y `tela-icon-theme` si están en
  los repositorios habilitados. Si aún usas ML4W con archivos `.conf`, revisa la
  compatibilidad con Lua antes de actualizar el compositor que comparten las sesiones.
- **Isla y bloqueo animado** usan `quickshell` (en ese COPR). Para las figuras del
  bloqueo en Fedora, ejecuta `shell/instalar-m3shapes.sh` como usuario desde la raíz
  de hyprd4n. El script pide sudo para las dependencias que falten y compila una
  revisión fija en `~/.local/share/hypr-shell/m3shapes`. Puedes repetirlo al actualizar
  Qt. En Arch usa `qt6-m3shapes` de AUR. Si falla Quickshell, entra hyprlock.
- **Bitwarden:** `rbw config set email …` y `rbw config set base_url …`, y después
  `rbw login`. Esos datos no van en el repo.
- **Fondos** en `~/Wallpapers/diurno` y `~/Wallpapers/nocturno`. Sin ellos
  queda un color liso. Hay una colección en `wallpapers/` de [dotfiles](https://github.com/Kedap/dotfiles).

### Ajustes por equipo

Las dos sesiones leen `~/.config/hypr-shell/maquina.lua`: monitores, teclado, navegador, editor, tema de
Kitty, animaciones e isla. Mis equipos y la tabla de opciones están en
[dotfiles](https://github.com/Kedap/dotfiles/tree/main/maquinas), con un instalador que lo enlaza todo. Sin ese
archivo la lite acepta `lite-local.lua`. Si tiene un error, la sesión abre igual y te avisa.

### PC del trabajo

La lite usa [Bibata Modern Ice](https://github.com/ful1e5/Bibata_Cursor) a 24 px.
Kitty carga tu configuración habitual y aplica un 90 % de opacidad en las ventanas
nuevas desde `shell/kitty/kitty.conf`.

En el USB BY Tech y el teclado virtual de input-remapper, `lite.lua` usa
`es(dvorak)` como ML4W. La tecla física `{` seguida de una vocal la acentúa.
AltGr con `´` y `+` escribe `[` y `]`. AltGr con las dos teclas a la derecha
de la Ñ escribe `{` y `}`. Los Corne siguen con su distribución de firmware.

Super+W abre Firefox Developer Edition, que el instalador no incluye. Está en el
[repositorio RPM de Mozilla](https://support.mozilla.org/en-US/kb/install-firefox-linux)
como `firefox-devedition`. WhatsApp sigue usando LibreWolf.

### Teclado de la laptop

La capa de `<>` y AltGr (flechas, paréntesis, Esc) es de input-remapper:

```sh
sudo dnf install input-remapper && sudo systemctl enable --now input-remapper
mkdir -p ~/.config && ln -s ~/Documentos/repos/dotfiles/input-remapper ~/.config/input-remapper-2
```

Esos presets están en [dotfiles](https://github.com/Kedap/dotfiles), no en este repo.

El preset `superTeclas` se carga solo al entrar, en el teclado integrado y en el USB.
Con Vial no hace falta instalarlo.

### Atajos

Los de arriba, más los de caelestia (`comun/atajos.lua` tiene la lista completa):

| Atajo | Acción |
| --- | --- |
| Super+H · Super+V · Super+Punto · Ctrl+Alt+Supr | apps · portapapeles · emoji · sesión |
| Print · Print y luego A · Super+Shift+C | menú de capturas · área · color |
| Super+Q · F · Alt+F · Espacio · P | cerrar · pantalla completa · maximizar · flotar · fijar |
| Super+Shift+S · Super+S · Ctrl+Super+Shift+↓ | enviar la ventana al espacio especial · mostrarlo u ocultarlo · devolver la ventana al escritorio actual |
| Super+1…0 · Super+Shift+1…0 · Super+Alt+1…0 | ir · mandar la ventana sin seguirla · llevarla |
| Ctrl+Super+1…0 | el mismo lugar en otro grupo de diez |
| Super+Shift+D · M · Shift+R · S · Ctrl+Shift+Esc | comunicación · música · tareas · special · btop |
| Super+W · C · E · Return | LibreWolf (en la lite, Firefox Developer Edition) · editor · Thunar · kitty |
| Super+L · Super+Shift+L | bloquear · suspender |
| Ctrl+Alt+C | borrar las notificaciones (el historial se abre con un clic en el reloj) |

### Fondo y colores

`shell/bin/fondo.sh IMAGEN` cambia el fondo y saca de él los colores de la barra,
los menús, los avisos, los bordes y el bloqueo; con `'#rrggbb'` cambia solo los
colores. Cada 3 horas toma una imagen de `~/Wallpapers/diurno` o `nocturno`, y otra
distinta para el bloqueo, que lleva sus propios colores. `fondo.sh --bloqueo IMAGEN`
cambia solo la del bloqueo, hasta el siguiente cambio. Las
plantillas están en `shell/matugen/`.

### Apps de cada special

La tabla de `shell/especiales.lua` indica qué abre cada atajo. Super+Shift+D
abre WhatsApp a todo el ancho. La lite abre también Thunderbird: WhatsApp queda a la
izquierda (62 %) y el correo a la derecha (38 %). En el lab, si abres Thunderbird por
tu cuenta, va al mismo espacio con ese reparto.
Super+M abre [Pear Desktop](https://github.com/pear-devs/pear-desktop) (YouTube Music), si está
instalado `pear-desktop`.
Super+Shift+R abre Todoist (`flatpak install flathub com.todoist.Todoist`).

Para guardar una ventana de Chrome, enfócala y pulsa Super+Shift+S. Usa Super+S
desde cualquier escritorio para verla. Solo se mueve la ventana que elegiste.

### Despierto

Para leer, presentar o ver algo largo: la pantalla no se apaga ni se bloquea sola y el
equipo no se duerme. Se enciende en el menú de sesión (Ctrl+Alt+Supr) y sale una taza
en la barra; un clic en ella, o «Dejar dormir» en el menú, lo apaga. También termina al
cerrar la sesión o al elegir Suspender. Cerrar la tapa sigue suspendiendo la laptop.

### Mochila

La laptop sigue trabajando con la tapa cerrada, para entrar por SSH desde el teléfono; en
el trabajo sirve para dejar la PC encendida y bloqueada. Está en el menú de sesión:

- Antes revisa Tailscale, SSH, la batería y que llegue un aviso de prueba al teléfono.
  Si falta algo lo dice, y puedes activarla igual.
- Bloquea, apaga la pantalla y pasa al perfil de ahorro. **Termina al desbloquear.**
- Los agentes avisan al teléfono cuando esperan o terminan, y solo con la Mochila encendida.
- Avisa al 20 % de batería y suspende al 10 %. También suspende si el procesador pasa
  2 minutos a 85 °C o más (`MOCHILA_TEMP`): en una mochila casi no hay ventilación.

Se prepara una vez:

```sh
sudo systemctl enable --now sshd tailscaled
# El punto de acceso del teléfono: que se conecte solo y no duerma el wifi
nmcli connection modify NOMBRE connection.autoconnect yes connection.autoconnect-priority 10 802-11-wireless.powersave 2
# Los hooks de los agentes usan esta ruta
mkdir -p ~/.local/bin && ln -sf "$PWD"/bin/{tmux-agent,mochila-mode} ~/.local/bin/
# Avisos: elige un tema largo e imposible de adivinar; quien lo sepa puede leerlos
mkdir -p ~/.config/tmux-agent
echo "url = \"https://ntfy.sh/agentes-$(head -c 15 /dev/urandom | base32 | tr A-Z a-z)\"" > ~/.config/tmux-agent/ntfy.curl
chmod 600 ~/.config/tmux-agent/ntfy.curl
```

El nombre del tema funciona como contraseña: no lo publiques. En el teléfono, instala ntfy y
suscríbete al mismo tema; en Android basta con escanear este código:

```sh
sed -n 's/^url = "https\(.*\)"$/ntfy\1/p' ~/.config/tmux-agent/ntfy.curl | tr -d '\n' | qrencode -t ansiutf8
```

`shell/bin/modo.sh revisar`
lo prueba todo sin activar nada.

Desde la terminal o por SSH es la misma: `mochila-mode on`, `on 30` (minutos), `off` y
`status`. Si no hay un Hyprland abierto solo impide que la laptop se suspenda: no hay nada que
bloquear, y no vigila batería ni temperatura. `mochila-mode topic` crea el tema de ntfy por ti
y `mochila-mode test` manda un aviso.

### Bloqueo

La pantalla se bloquea a los 5 minutos y antes de suspender; se apaga a los 5:30.
No suspende sola. Muestra tu foto (`~/.face`), la distribución del teclado y una línea con la
batería, el modo activo y cuántos agentes esperan o terminaron. Con Quickshell añade la
canción (álbum, avance y controles), la próxima reunión con su título y su hora, y el número de
notificaciones nuevas, nunca su contenido.

Cada letra entra como un polígono distinto (`shell/quickshell/bloqueo.qml`, con
`qt6-m3shapes`). Si Quickshell no carga o se cae, la pantalla sigue cerrada y entra
hyprlock, que es también el que se usa sin Quickshell. Si algo se atasca: Ctrl+Alt+F3, inicia sesión
y `pkill -f bloqueo.qml` te deja en hyprlock.

### Barra

`shell/waybar/config.jsonc` tiene los módulos y `shell/matugen/waybar.css` el
estilo. Los dibujos están en `shell/waybar/iconos/`, en tonos pastel que `fondo.sh`
acerca al color del fondo (`shell/matugen/iconos.sed`); otro concepto es otra
carpeta con los mismos nombres. Pac-Man es el workspace donde estás (rosa y con moño
si es el del otro monitor), los fantasmas tienen ventanas y las bolitas están vacías.
Un fantasma azul que parpadea pide atención: no te cambia de workspace, vas con un
clic. Mensajes, música, btop y tareas tienen su símbolo mientras estén abiertos.

Las notificaciones salen encima del reloj. Para eso waybar no reserva su espacio:
lo deja `gaps_out` en `shell/nucleo.lua`. El logo es un fantasma con sombrero en el
lab y unas cerezas en la lite.

| Módulo | Clic |
| --- | --- |
| Logo | lanzador |
| Agentes (solo si alguno espera) | va al pane del agente |
| Candado | bloquea Bitwarden |
| Bandeja (Discord y demás) | abre la app; el clic derecho, su menú |
| Sol | con la isla, panel de volumen y brillo; la rueda cambia el brillo de esa pantalla |
| Volumen | silencia; la rueda cambia de 5 en 5; con la isla, el clic derecho abre el panel |
| Red | nm-connection-editor |

El aviso de espera se retira solo cuando ese agente continúa, termina o se
cierra su panel de tmux. Si ya lo estás viendo, aparece sin sonido ni aviso al
teléfono. Puedes descartar el aviso a mano y la barra seguirá indicando la espera.

Las teclas de brillo y la rueda sobre el sol van de 5 en 5 y cambian la pantalla donde
estás (`shell/bin/brillo.sh`): la de la laptop con `brightnessctl` y una externa con
`ddcutil`. El 0 % es tenue, nunca apagado, y el recorrido es más fino con poca luz. El
monitor tiene que admitir DDC/CI, que a veces hay que activar en su propio menú; se
comprueba con `ddcutil detect`. Si no lo admite, como muchas teles, cambia la de la laptop.

Memoria de referencia (Pss, un monitor): waybar 33 MB, swaybg 4 MB.

### Isla

En el lab, el centro de la barra es una isla de Quickshell (`shell/quickshell/isla.qml`)
que se transforma. Es también el servidor de notificaciones; sin Quickshell se usan
mako y el reloj de waybar, como en la lite.

| Dónde | Acción |
| --- | --- |
| Clic en el reloj | historial, con botones para silenciar y borrar |
| Clic en la canción | carátula, controles, avance y letra; el clic central pausa. Se adelanta arrastrando la baya, con ←→ (5 s) o con un clic en un verso; Espacio pausa |
| Clic en el sol, o Super+O | centro de control. Volumen y brillo de cada pantalla: se arrastra a Pac-Man, o rueda (2 en 2), o flechas (1 en 1; con Shift, 10); clic en el altavoz silencia |
| Cambiar volumen o brillo | la isla lo enseña un momento; también se puede arrastrar ahí |
| Clic en un aviso | abre la app si lo permite; si no, lo descarta (clic derecho, siempre) |
| Escape o clic fuera | cierra el panel |

**Centro de control:** WiFi, Bluetooth, luz cálida, Mochila, el panel de agentes, salida de audio (si hay más de una), perfil
de energía y los fondos del día o de la noche. Tab o ↑↓ cambian de fila, ←→ eligen y Enter aplica. Lo que
el equipo no tiene no aparece (`shell/bin/controles.sh`).

**Agentes** (su botón en el centro de control, o clic derecho en el módulo de la barra): quién espera, terminó o trabaja, su proyecto y
rama, cuánto lleva y sus últimas líneas. Enter o un clic te llevan a su pane. Con R le
respondes desde ahí si está esperando: en un menú, con el número. Si la pregunta cambió mientras escribías, no se
envía. Abajo salen los escritorios de
[hyprghost](https://github.com/Kedap/hyprghost) abiertos; un clic enseña o esconde el suyo.

**Próxima reunión:** desde una hora antes sale junto al reloj, con un botón para entrar si es de Meet, Zoom, Teams,
Webex, Jitsi o Whereby. Si coinciden varias se alternan cada 10 segundos («1/2»); con el puntero encima se detiene y la
rueda pasa a la siguiente. Se lee de Thunderbird sin modificarlo (`shell/bin/proxima.py`), y hace falta que guarde
copia: clic derecho en el calendario → Propiedades → **Soporte sin conexión**. Se actualiza mientras Thunderbird
esté abierto.

Con un panel abierto, los avisos salen en una burbuja debajo y no te quitan los controles.
El volumen y el brillo salen igual, como un pasillo de Pac-Man: al subir se come a los fantasmas y al
bajar lo persiguen. Se arrastra o se mueve con la rueda.

El panel de música toma los colores de la carátula: fondo, botones, avance y el verso que suena.

Con él abierto hay fiesta desde que cambias el volumen hasta
que cierras el panel, pausas o pasa otra canción (un clic en la carátula la enciende o la apaga).
También en el estribillo: las líneas que vuelven (`shell/bin/estribillo.py`) o, si la letra no lo dice,
cuando la canción recupera la fuerza. Mientras dura, la letra crece, la tarjeta late con los graves y
dibuja las frecuencias. Cada género baila a su manera y da su forma a la carátula y los botones: picos
en el rock, engranaje en la electrónica, letra palabra por palabra en lo urbano (en el
reguetón salta y todo se mece al tempo del dembow; en el rap, sobrio, el color del disco es
para las palabras que riman), letra que se pinta
despacio en el R&B, flor en lo latino, un vinilo que gira en el lo-fi, luz
de vela y pétalos en el bolero; en los openings de anime y Vocaloid, flores de cerezo, la letra que se
pinta como en un karaoke y, al entrar el estribillo, franjas y líneas de velocidad; en los corridos tumbados,
seis cuerdas que siguen el contorno de la letra, con una púa que avanza con el verso (calculado:
la letra solo trae cuándo empieza cada uno). Las guitarras pulsan esas cuerdas, el tololoche
las tres gruesas de abajo, y cuando entran todos a la vez se rasguean;
mientras la banda entera toca por encima de lo normal, tiemblan sin parar, y una guitarra
eléctrica entra como una línea encendida que sigue la melodía. Un clic en el género (o en «¿Qué estilo
es?») deja elegir otro, y un ánimo, que matiza el estilo sin quitarle lo suyo: triste (todo más lento, luz
fría y lluvia), romántica (luz rosa y corazones) o eufórica (más fuerte, con un destello y chorros de
chispas en cada golpe). Se recuerda para esa canción en `~/.config/hypr-shell/bailes`. Si la letra parece
triste (`shell/quickshell/pena.js`), sale «¿Triste?» para ponerlo de un clic: no se aplica solo, porque
se equivoca.
En lo urbano y la electrónica, cuando el bajo calla la tarjeta queda a media luz, y estalla cuando vuelve.
Si no hay letra, la fiesta empieza sola y las frecuencias ocupan su lugar; un hip-hop sin letra se trata
como lo-fi.
`shell/bin/ritmo.py` mide lo que suena por la salida, no el micrófono, solo con el panel abierto y la
canción sonando, y no guarda nada.

La letra viene de [LRCLIB](https://lrclib.net) (`shell/bin/letras.sh`): al abrir el panel de
música se le mandan el título, el artista, el álbum y la duración. Lo encontrado se guarda en
`~/.cache/hypr-shell/letras`. El género viene del catálogo de
iTunes y el de Deezer (`shell/bin/genero.sh`), a los que se les mandan solo el título y el artista; queda en
`~/.cache/hypr-shell/generos`. Un opening suele estar como J-pop o rock: se reconoce porque muchos artistas
lo versionan en discos de anime (otra pregunta a iTunes, con el título).
Cuenta la canción exacta; si solo aparece el artista, o si es música mexicana reciente (ningún catálogo
nombra los corridos tumbados), `shell/bin/oido.py` puede decidir por el sonido: escucha 15 segundos de la
salida, con el panel abierto, y si no lo tiene claro se queda lo del catálogo. Viene activado en el lab y
no en la lite; `isla_oido = true` o `false` en `maquina.lua` lo cambia. No pide nada más que Python; para
recalcular sus pesos, `shell/oido/entrenar.py`.

Algunos reproductores, como SimpMusic, no publican en Linux ni la duración ni por dónde van: la
duración sale de LRCLIB y el avance lo cuenta la isla (por eso lleva «~»). Si adelantas dentro
del reproductor, toca el verso que suena para volver a cuadrarlo.

`shell/bin/isla.sh si` o `no` la enciende o la quita al momento y lo recuerda en ese
equipo (`~/.config/hypr-shell/isla`). Sin elegir vale `isla` de los ajustes del equipo; si
tampoco está: sí en el lab, no en la lite.

Las bolitas que se come Pac-Man son el tiempo que le queda al aviso; con el puntero encima se
detiene. Los avisos de los agentes van en lila y un clic lleva a su terminal; el rojo queda
para lo grave. Las críticas esperan un clic, pero dejan pasar a las demás y luego vuelven.
Memoria con un monitor (Pss): 143 MB con la isla y 33 MB con mako, contando barra y fondo.

### WhatsApp con privacidad

`shell/bin/whatsapp.sh` usa un perfil propio de LibreWolf en
`~/.local/share/whatsapp-web`, así los chats no quedan en el navegador de siempre.
Para que nadie lea ni escriba si te alejas, activa el bloqueo de WhatsApp Web una
sola vez: Ajustes → Privacidad → Bloqueo de la aplicación, con contraseña y
bloqueo tras 1 minuto. Super+L bloquea toda la pantalla.

Super+G lista los chats con apodo y luego los recientes. Escribe para filtrar, con o sin
tildes, y Enter abre el chat con el cursor en el mensaje. Si no está en la lista, escribe su
nombre completo y Enter lo busca en WhatsApp; cuando no hay una coincidencia única, quedan los
resultados para elegir.

**Alt+A** pone, cambia o quita (dejándolo vacío) el apodo del chat señalado. Se guardan en
`~/.config/hypr-shell/alias-whatsapp`, uno por línea, y también puedes editarlos a mano:

```
mamá = María Pérez
```

La lista guarda hasta 100 nombres, nunca mensajes, en `~/.local/state/hypr-rofi/chats` (solo tú
puedes leerla). Se actualiza al pulsar Super+G con WhatsApp abierto y crece con el uso; para
vaciarla, borra el archivo. El primer arranque de WhatsApp puede tardar más de 20 s.

## Probar sin estorbar

[hyprghost](https://github.com/Kedap/hyprghost) abre un Hyprland oculto para probar
menús y configuraciones sin tocar la sesión en uso.

## Licencia

[MIT](LICENSE). Los nombres de los emoji vienen de Unicode CLDR y conservan la suya (`comun/rofi/emoji.LICENSE`).
