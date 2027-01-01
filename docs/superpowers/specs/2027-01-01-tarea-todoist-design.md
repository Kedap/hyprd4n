# Agregar tareas a Todoist desde rofi (Super+Shift+T)

Fecha: 2027-01-01. Tamaño: cambio pequeño. Estado: aprobado por el usuario (2027-01-01).

## Intención

Anotar una tarea sin soltar el teclado, con la fecha en lenguaje natural
(«Revisar PR mañana 9am #codefy»), y que Todoist avise en el teléfono y el reloj.

## Qué hace

- **Super+Shift+T** abre `menu.sh tarea` en los tres perfiles.
- Enter manda el texto tal cual a Todoist (Quick Add), que interpreta fecha, `#proyecto`,
  `@etiqueta` y prioridad `p1`…`p4`. Vacío no hace nada; Escape cierra.
- Una notificación muestra cómo quedó: título, fecha y proyecto. Si no tiene hora, dice que no avisará.
- Si falla, el cuadro vuelve con el texto escrito y el motivo.
- Si se corta la espera, avisa de que la tarea pudo haberse creado: reintentar podría duplicarla.
- La primera vez, o si Todoist rechaza el token, lo pide en un cuadro oculto y lo guarda en el
  llavero (`secret-tool`). Nunca va en el repo, en los argumentos de un proceso ni en un aviso.

## Restricciones verificadas

- `POST https://api.todoist.com/api/v1/tasks/quick`, con `Authorization: Bearer`. Cuerpo: `text` y
  `auto_reminder` (por omisión `false`: hay que mandarlo en `true` para que haya aviso).
- El idioma de las fechas es el de la cuenta; este punto de la API no admite elegirlo.
- Lo que Todoist no entiende se queda en el título: por eso la notificación lo enseña.
- El plan gratuito solo tiene recordatorios automáticos, en tareas con fecha y hora.

## Enfoques

1. **rofi + Quick Add (elegido).** Reutiliza el tema y `menu.sh`; Todoist interpreta el texto.
2. wofi: habría que rehacer el estilo y el cambio de modo.
3. Interpretar la fecha aquí, como `agenda.py`: otro intérprete que mantener, sin ganar nada.

## No metas

Listar, completar o editar tareas; un icono nuevo en el riel; guardar tareas sin conexión.

## Queda a quien lo construya

Nombres internos, textos y pruebas, siguiendo `AGENTS.md`. Las pruebas no llaman a Todoist ni
tocan el llavero real.
