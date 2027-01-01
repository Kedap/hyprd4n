-- Config personal de Hyprland (se carga después de la de caelestia).
-- Es un enlace a caelestia/ del repo; ver README.md.

local enlace = io.popen("readlink -f '" .. debug.getinfo(1, "S").source:sub(2) .. "'")
local ESCRITORIO = enlace:read("l"):match("^(.*)/caelestia/")
enlace:close()
package.path = ESCRITORIO .. "/comun/?.lua;" .. package.path

require("teclado")

-- Atajos compartidos (comun/atajos.lua). comunicacion, todo, terminal
-- y notificaciones los registra caelestia desde hypr-vars.lua.
local acciones = {
    bitwarden = hl.dsp.exec_cmd(ESCRITORIO .. "/comun/rofi/menu.sh bitwarden"),
    whatsapp = hl.dsp.exec_cmd(ESCRITORIO .. "/comun/rofi/menu.sh whatsapp"),
    agenda = hl.dsp.exec_cmd(ESCRITORIO .. "/comun/rofi/menu.sh agenda"),
    tarea = hl.dsp.exec_cmd(ESCRITORIO .. "/comun/rofi/menu.sh tarea"),
    captura = hl.dsp.exec_cmd(ESCRITORIO .. "/comun/rofi/menu.sh captura"),
}
for accion, dir in pairs({ izq = "left", abajo = "down", arriba = "up", der = "right" }) do
    acciones["foco_" .. accion] = hl.dsp.focus({ direction = dir })
    acciones["mover_" .. accion] = hl.dsp.window.move({ direction = dir })
end
require("atajos").aplicar(acciones, function(tecla, accion, flags)
    if flags then hl.bind(tecla, accion, flags) else hl.bind(tecla, accion) end
end)

-- Wallpaper aleatorio día/noche cada 3 horas
hl.on("hyprland.start", function()
    hl.exec_cmd(ESCRITORIO .. "/comun/wallpaper.fish ~/Wallpapers 10800")
end)
