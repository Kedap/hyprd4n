-- Entrada del perfil lite: Hyprland --config .../shell/lite.lua
local ESCRITORIO = debug.getinfo(1, "S").source:match("^@(.*)/shell/[^/]+$")
package.path = ESCRITORIO .. "/shell/?.lua;" .. ESCRITORIO .. "/comun/?.lua;" .. package.path

local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local ruta = config .. "/hypr-shell/lite-local.lua"
local opciones = {}
local archivo = io.open(ruta, "r")
if archivo then
    archivo:close()
    opciones = assert(dofile(ruta), "lite-local.lua debe devolver una tabla")
end

require("nucleo")("lite", opciones)
if opciones.teclado then hl.config({ input = opciones.teclado }) end

-- La distribución de ML4W en el teclado del trabajo, directo o con input-remapper.
for _, nombre in ipairs({
    "by-tech-usb-gaming-keyboard", "by-tech-usb-gaming-keyboard-1",
    "by-tech-usb-gaming-keyboard-2", "input-remapper-keyboard",
}) do
    hl.device({ name = nombre, kb_layout = "es", kb_variant = "dvorak" })
end

hl.env("KITTY_CONFIG_DIRECTORY", ESCRITORIO .. "/shell/kitty")
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.config({ cursor = { enable_hyprcursor = false } })
