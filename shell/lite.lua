-- Entrada del perfil lite: Hyprland --config .../shell/lite.lua
local ESCRITORIO = os.getenv("ESCRITORIO") or (os.getenv("HOME") .. "/Documentos/repos/hyprd4n")
package.path = ESCRITORIO .. "/shell/?.lua;" .. ESCRITORIO .. "/comun/?.lua;" .. package.path

require("nucleo")("lite")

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
