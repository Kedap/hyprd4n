-- Entrada del perfil lite: Hyprland --config .../shell/lite.lua
local ESCRITORIO = debug.getinfo(1, "S").source:match("^@(.*)/shell/[^/]+$")
package.path = ESCRITORIO .. "/shell/?.lua;" .. ESCRITORIO .. "/comun/?.lua;" .. package.path

local equipo = require("equipo")
local opciones = equipo.leer("lite")
require("nucleo")("lite", opciones)

-- La distribución de ML4W en el teclado del trabajo, directo o con input-remapper.
for _, nombre in ipairs({
    "by-tech-usb-gaming-keyboard", "by-tech-usb-gaming-keyboard-1",
    "by-tech-usb-gaming-keyboard-2", "input-remapper-keyboard",
}) do
    hl.device({ name = nombre, kb_layout = "es", kb_variant = "dvorak" })
end

hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.config({ cursor = { enable_hyprcursor = false } })
equipo.aplicar(opciones, "lite")
