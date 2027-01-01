-- Lo propio de cada equipo: monitores, teclado, apps, tema de Kitty, animaciones e isla.
-- Se lee de ~/.config/hypr-shell/maquina.lua; la lite acepta también lite-local.lua.
local ESCRITORIO = debug.getinfo(1, "S").source:match("^@(.*)/shell/[^/]+$")
local CONFIG = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local M = {}

-- Un archivo roto no impide entrar: se avisa (bin/arranque.sh) y valen los ajustes del perfil.
function M.leer(perfil)
    for _, nombre in ipairs(perfil == "lite" and { "maquina.lua", "lite-local.lua" } or { "maquina.lua" }) do
        local ruta = CONFIG .. "/hypr-shell/" .. nombre
        local archivo = io.open(ruta, "r")
        if archivo then
            archivo:close()
            local ok, opciones = pcall(dofile, ruta)
            if ok and type(opciones) == "table" then return opciones end
            hl.env("HYPR_EQUIPO_ERROR", nombre .. ": " .. (ok and "debe devolver una tabla" or tostring(opciones)))
            return {}
        end
    end
    return {}
end

-- Después del núcleo, para que lo del equipo gane.
function M.aplicar(opciones, perfil)
    for _, monitor in ipairs(opciones.monitores or {}) do hl.monitor(monitor) end
    if opciones.teclado then hl.config({ input = opciones.teclado }) end
    for nombre, t in pairs(opciones.teclados or {}) do
        hl.device({ name = nombre, kb_layout = t.kb_layout, kb_variant = t.kb_variant or "" })
    end

    local propia, kitty = CONFIG .. "/kitty", perfil == "lite" and ESCRITORIO .. "/shell/kitty" or nil
    if opciones.kitty_config_perfil == false then kitty = nil end
    if opciones.kitty_tema == "ayu-mirage" or opciones.kitty_tema == "kanagawa" then
        hl.env("KITTY_TEMA_LITE", opciones.kitty_tema)
        hl.env("KITTY_BASE_LITE", kitty or propia)
        hl.env("KITTY_CONFIG_DIRECTORY", ESCRITORIO .. "/shell/kitty/temas")
    elseif kitty or opciones.kitty_config_perfil == false then
        hl.env("KITTY_CONFIG_DIRECTORY", kitty or propia)
    end

    if opciones.isla ~= nil then hl.env("HYPR_ISLA", opciones.isla and "si" or "no") end
    local oido = opciones.isla_oido
    if oido == nil then oido = perfil == "lab" end
    hl.env("HYPR_ISLA_OIDO", oido and "1" or "0")
    hl.env("HYPR_ISLA_AVISOS_FIJOS", opciones.isla_avisos_fijos and "1" or "0")
end

return M
