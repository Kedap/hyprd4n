-- Pruebas del núcleo del lab (shell/) con un hl simulado.
-- Uso: lua tests/lab.test.lua
local raiz = io.popen("cd '" .. (arg[0]:match("^(.*)/tests/[^/]+$") or ".") .. "' && pwd"):read("l")
local tmp = io.popen("mktemp -d"):read("l")
package.path = raiz .. "/shell/?.lua;" .. raiz .. "/comun/?.lua;" .. package.path

local entorno = { ESCRITORIO = "/otro", HOME = tmp } -- cada copia usa sus propios archivos
local getenv = os.getenv
os.getenv = function(k) -- luacheck: ignore
    if entorno[k] ~= nil then return entorno[k] end
    return getenv(k)
end

local function escribir(ruta, texto)
    os.execute("mkdir -p '" .. ruta:match("^(.*)/") .. "'")
    local f = assert(io.open(ruta, "w"))
    f:write(texto)
    f:close()
end

local function norm(t) return (t:gsub("%s+", ""):lower()) end

-- Todo lo que no se simula devuelve algo que se puede llamar e indexar.
local function nada()
    return setmetatable({}, { __index = function() return nada end, __call = nada })
end

local r -- lo registrado por el hl simulado
local function simular()
    r = { binds = {}, input = {}, dispositivos = {}, env = {}, exec = {}, despachos = {}, ventanas = {}, col = {}, reglas = {}, animaciones = {}, monitores = {} }
    _G.hl = setmetatable({
        config = function(c)
            for k, v in pairs(c.input or {}) do r.input[k] = v end
            if c.general then r.col = c.general.col end
            if c.decoration then r.decoracion = c.decoration end
            if c.animations then r.animadas = c.animations.enabled end
        end,
        device = function(d) r.dispositivos[d.name] = d end,
        monitor = function(m) r.monitores[#r.monitores + 1] = m end,
        env = function(k, v) r.env[k] = v end,
        bind = function(tecla, accion, flags)
            assert(accion ~= nil, "atajo sin acción: " .. tecla)
            r.binds[#r.binds + 1] = { tecla = tecla, accion = accion, flags = flags }
        end,
        exec_cmd = function(c)
            r.exec[#r.exec + 1] = c
            r.antes_de_lanzar = #r.despachos
        end,
        animation = function(a) r.animaciones[a.leaf] = a end,
        window_rule = function(x) r.reglas[#r.reglas + 1] = x end,
        layout = { register = function(nombre, proveedor) r[nombre] = proveedor.recalculate end },
        workspace_rule = function(regla) r[regla.workspace] = regla.layout end,
        dispatch = function(d) r.despachos[#r.despachos + 1] = d end,
        get_windows = function() return r.ventanas end,
        get_active_special_workspace = function() return r.special end,
        get_active_workspace = function() return { id = r.ws or 1 } end,
        dsp = setmetatable({
            focus = function(x) return { "focus", x.workspace } end,
            workspace = { toggle_special = function(n) return { "special", n } end },
            window = setmetatable({ move = function(x) return { "move", x.workspace, x.follow } end }, { __index = function() return nada end }),
            exec_cmd = function(c) return { "exec", c } end,
        }, { __index = function() return nada() end }),
    }, { __index = function() return nada end })
end

local function cargar(perfil)
    simular()
    for _, m in ipairs({ "nucleo", "especiales", "atajos", "teclado", "equipo" }) do package.loaded[m] = nil end
    dofile(raiz .. "/shell/" .. perfil .. ".lua")
end
local function cargar_lab() cargar("lab") end

local function accion(tecla)
    for _, b in ipairs(r.binds) do
        if norm(b.tecla) == norm(tecla) then return b.accion end
    end
    error("nadie registra " .. tecla)
end

local pruebas = {}

function pruebas.lite_ligera()
    entorno.PATH = "/usr/bin"
    cargar("lite")
    assert(r.env.PATH == "/usr/bin:" .. tmp .. "/.local/bin")
    entorno.PATH = nil
    assert(r.env.HYPR_PERFIL == "lite", "perfil: " .. tostring(r.env.HYPR_PERFIL))
    assert(r.env.KITTY_CONFIG_DIRECTORY == raiz .. "/shell/kitty")
    assert(r.env.XCURSOR_THEME == "Bibata-Modern-Ice")
    for _, nombre in ipairs({"by-tech-usb-gaming-keyboard", "input-remapper-keyboard"}) do
        local d = r.dispositivos[nombre]
        assert(d.kb_layout == "es" and d.kb_variant == "dvorak")
    end
    assert(r.dispositivos["foostan-corne-v4"].kb_variant == "")
    local p = assert(io.popen("xkbcli compile-keymap --layout es --variant dvorak"))
    local teclas = p:read("a")
    assert(p:close())
    assert(teclas:match("key <AC11>[^\n]*%[%s*dead_acute,%s*dead_diaeresis,%s*braceleft,"))
    assert(teclas:match("key <AD11>[^\n]*,%s*bracketleft,"))
    assert(teclas:match("key <AD12>[^\n]*,%s*bracketright,"))
    assert(not r.decoracion.blur.enabled and not r.decoracion.shadow.enabled, "la lite no lleva blur ni sombras")
    for hoja, a in pairs(r.animaciones) do assert(a.speed <= 2, hoja .. " tarda " .. a.speed) end
    local n = #r.binds
    cargar("lab")
    assert(r.decoracion.blur.enabled and r.decoracion.shadow.enabled, "el lab sí")
    assert(n == #r.binds and n > 50, "los atajos deben ser los mismos")
end

function pruebas.ventana_especial()
    cargar("lite")
    local enviar = accion("SUPER+SHIFT+S")
    assert(enviar[1] == "move" and enviar[2] == "special:special" and enviar[3] == false)
    assert(accion("CTRL+SUPER+SHIFT+Down")[2] == "e+0")
end

local function comunicacion(perfil, whatsapp)
    cargar(perfil)
    assert(r["special:comunicacion"] == "lua:comunicacion")
    local function destino(clase)
        return { window = { class = clase }, place = function(self, caja) self.caja = caja end }
    end
    local chat, correo = destino("whatsapp"), destino("net.thunderbird.Thunderbird")
    local ctx = {
        split = function(_, _, lado, fraccion) return {lado, fraccion} end,
        column = function(_, i, n) return {i, n} end,
    }
    for _, orden in ipairs({{chat, correo}, {correo, chat}}) do
        ctx.targets = orden
        r.comunicacion(ctx)
        assert(chat.caja[1] == "left" and chat.caja[2] == whatsapp, perfil .. ": " .. chat.caja[2])
        assert(correo.caja[1] == "right" and math.abs(correo.caja[2] - (1 - whatsapp)) < 1e-9)
    end
    ctx.targets = {correo}
    r.comunicacion(ctx)
    assert(correo.caja[1] == 1 and correo.caja[2] == 1)
end
function pruebas.comunicacion_lab() comunicacion("lab", 0.62) end
function pruebas.comunicacion_lite() comunicacion("lite", 0.62) end

-- Solo la lite abre Thunderbird; en el lab, si lo abres tú, va al mismo special.
function pruebas.thunderbird_solo_en_la_lite()
    local function abre(perfil)
        cargar(perfil)
        accion("SUPER+SHIFT+D")()
        return table.concat(r.exec, " ")
    end
    local lab = abre("lab")
    assert(lab:find("whatsapp.sh", 1, true) and not lab:find("thunderbird", 1, true), lab)
    local regla
    for _, x in ipairs(r.reglas) do
        if x.workspace == "special:comunicacion" and x.match.class:find("thunderbird", 1, true) then regla = true end
    end
    assert(regla, "Thunderbird ya no va a su special")
    local lite = abre("lite")
    assert(lite:find("whatsapp.sh", 1, true) and lite:find("thunderbird", 1, true), lite)
end

function pruebas.destino()
    simular()
    local d = require("especiales").destino
    for _, c in ipairs({ { 1, 3, false, 3 }, { 14, 3, false, 13 }, { 10, 10, false, 10 }, { 14, 3, true, 24 }, { 1, 1, true, 1 }, { -98, 2, false, 2 } }) do
        local got = d(c[1], c[2], c[3])
        assert(got == c[4], ("destino(%d,%d,%s) = %s, esperaba %d"):format(c[1], c[2], tostring(c[3]), got, c[4]))
    end
end

function pruebas.todas_las_acciones()
    cargar_lab()
    local vistas = {}
    for _, b in ipairs(r.binds) do
        assert(not vistas[norm(b.tecla)], "tecla repetida: " .. b.tecla)
        vistas[norm(b.tecla)] = true
    end
    for _, e in ipairs(require("atajos").teclas) do
        assert(vistas[norm(e.tecla)], "el lab no atiende " .. e.accion .. " (" .. e.tecla .. ")")
    end
    for i = 0, 9 do
        for _, m in ipairs({ "SUPER+", "SUPER+SHIFT+", "SUPER+ALT+", "CTRL+SUPER+", "CTRL+SUPER+ALT+" }) do
            assert(vistas[norm(m .. i)], "falta " .. m .. i)
        end
    end
end

-- Si hyprlock muere, Super+L tiene que poder volver a bloquear desde la pantalla bloqueada.
function pruebas.bloquear_con_la_pantalla_bloqueada()
    cargar_lab()
    for _, b in ipairs(r.binds) do
        if norm(b.tecla) == "super+l" then return assert(b.flags and b.flags.locked) end
    end
    error("nadie registra SUPER+L")
end

-- La lite reconoce Firefox y las dos variantes del nombre de Firefox Developer Edition.
function pruebas.navegador()
    local function abre(perfil, instalado)
        cargar(perfil)
        local bin = tmp .. "/nav"
        os.execute("rm -rf '" .. bin .. "'; mkdir -p '" .. bin .. "'")
        for _, n in ipairs({ instalado, "notify-send" }) do
            escribir(bin .. "/" .. n, "#!/bin/sh\necho " .. n .. "\n")
        end
        os.execute("chmod +x '" .. bin .. "/'*")
        escribir(tmp .. "/nav.sh", accion("SUPER+W")[2])
        local p = assert(io.popen(("PATH='%s' /bin/sh '%s/nav.sh'"):format(bin, tmp)))
        local s = p:read("l"); p:close()
        return s
    end
    assert(abre("lab", "librewolf") == "librewolf")
    assert(abre("lite", "firefox-devedition") == "firefox-devedition")
    assert(abre("lite", "firefox-developer-edition") == "firefox-developer-edition")
    assert(abre("lite", "firefox") == "firefox")
    assert(abre("lite", "librewolf") == "notify-send")
end

function pruebas.opciones_locales_lite()
    entorno.XDG_CONFIG_HOME = tmp .. "/local"
    escribir(entorno.XDG_CONFIG_HOME .. "/hypr-shell/lite-local.lua", [[
return {
    navegador = "firefox", editor = "kitty mi-nvim", teclado = { kb_layout = "mx" },
    kitty_config_perfil = false, isla_avisos_fijos = true, isla_oido = true,
}
]])
    cargar("lite")
    assert(accion("SUPER+W")[2] == "firefox")
    assert(accion("SUPER+C")[2] == "kitty mi-nvim")
    assert(r.env.KITTY_CONFIG_DIRECTORY == entorno.XDG_CONFIG_HOME .. "/kitty")
    assert(r.env.HYPR_ISLA_AVISOS_FIJOS == "1")
    assert(r.env.HYPR_ISLA_OIDO == "1")
    assert(r.input.kb_layout == "mx")
    assert(r.dispositivos["input-remapper-keyboard"].kb_layout == "es")
    for _, tema in ipairs({ "ayu-mirage", "kanagawa" }) do
        escribir(entorno.XDG_CONFIG_HOME .. "/hypr-shell/lite-local.lua",
            ('return { kitty_config_perfil = false, kitty_tema = "%s" }'):format(tema))
        cargar("lite")
        assert(r.env.KITTY_CONFIG_DIRECTORY == raiz .. "/shell/kitty/temas")
        assert(r.env.KITTY_BASE_LITE == entorno.XDG_CONFIG_HOME .. "/kitty")
        assert(r.env.KITTY_TEMA_LITE == tema)
    end
    escribir(entorno.XDG_CONFIG_HOME .. "/hypr-shell/lite-local.lua", "return { editor = false }")
    cargar("lite")
    assert(r.env.HYPR_ISLA_AVISOS_FIJOS == "0")
    assert(r.env.HYPR_ISLA_OIDO == "0")
    for _, b in ipairs(r.binds) do assert(norm(b.tecla) ~= "super+c") end
    cargar("lab")
    assert(r.env.HYPR_ISLA_OIDO == "1")
    assert(accion("SUPER+W")[2] == "librewolf")
    assert(accion("SUPER+C")[1] == "exec")
    assert(r.input.kb_layout == "latam")
    entorno.XDG_CONFIG_HOME = nil
end

-- maquina.lua (install.sh de dotfiles) vale para los dos perfiles y gana a lite-local.lua
local function con_equipo(texto, perfil)
    entorno.XDG_CONFIG_HOME = tmp .. "/equipo"
    os.execute("rm -rf '" .. tmp .. "/equipo'")
    escribir(tmp .. "/equipo/hypr-shell/lite-local.lua", 'return { navegador = "del-local" }')
    if texto then escribir(tmp .. "/equipo/hypr-shell/maquina.lua", texto) end
    local ok, err = pcall(cargar, perfil)
    entorno.XDG_CONFIG_HOME = nil
    assert(ok, err)
end

function pruebas.equipo_maquina_gana()
    con_equipo('return { navegador = "del-equipo", isla = true }', "lite")
    assert(accion("SUPER+W")[2] == "del-equipo" and r.env.HYPR_ISLA == "si")
    con_equipo('return { navegador = "del-equipo", isla = false }', "lab")
    assert(accion("SUPER+W")[2] == "del-equipo" and r.env.HYPR_ISLA == "no")
    con_equipo(nil, "lite")
    assert(accion("SUPER+W")[2] == "del-local" and r.env.HYPR_ISLA == nil)
end

function pruebas.equipo_en_lab()
    con_equipo('return { kitty_tema = "kanagawa", teclado = { kb_layout = "us" }, teclados = { ["mi-corne"] = { kb_layout = "latam" } } }', "lab")
    assert(r.env.KITTY_TEMA_LITE == "kanagawa" and r.env.KITTY_BASE_LITE == tmp .. "/equipo/kitty")
    assert(r.input.kb_layout == "us" and r.dispositivos["mi-corne"].kb_layout == "latam")
    cargar_lab()
    assert(r.env.KITTY_CONFIG_DIRECTORY == nil, "sin equipo, el lab usa la Kitty de siempre")
end

function pruebas.equipo_monitores()
    con_equipo('return { monitores = { { output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = 1 } } }', "lab")
    assert(#r.monitores == 2 and r.monitores[1].output == "" and r.monitores[2].output == "DP-1")
end

function pruebas.equipo_animaciones()
    con_equipo('return { animaciones = "completas" }', "lite")
    assert(r.animaciones.windowsMove.speed == 6)
    con_equipo('return { animaciones = "cortas" }', "lab")
    assert(r.animaciones.windowsMove.speed == 2)
    con_equipo("return { animaciones = false }", "lab")
    assert(r.animadas == false)
end

-- Un archivo roto no puede dejarte sin sesión
function pruebas.equipo_roto_no_impide_entrar()
    for _, mal in ipairs({ "return {", "return 3", "error('x')" }) do
        con_equipo(mal, "lite")
        assert(accion("SUPER+Return"))
        assert(r.env.HYPR_EQUIPO_ERROR:find("maquina.lua", 1, true))
    end
end

function pruebas.numeros()
    cargar_lab()
    r.ws = 14
    for tecla, esperado in pairs({
        ["SUPER+3"] = "focus 13 nil", ["SUPER+0"] = "focus 20 nil", ["CTRL+SUPER+3"] = "focus 24 nil",
        ["SUPER+ALT+3"] = "move 13 nil", ["SUPER+SHIFT+3"] = "move 13 false", ["CTRL+SUPER+ALT+3"] = "move 24 nil",
    }) do
        accion(tecla)()
        local d = r.despachos[#r.despachos]
        local got = table.concat({ d[1], tostring(d[2]), tostring(d[3]) }, " ")
        assert(got == esperado, tecla .. ": " .. got .. ", esperaba " .. esperado)
    end
end

-- Hyprland compara con el primer símbolo de la tecla: "=" pide Shift en latam.
function pruebas.teclas_sin_shift()
    for _, variante in ipairs({ "", "dvorak" }) do
        local hay = {}
        local p = assert(io.popen("xkbcli compile-keymap --layout latam --variant '" .. variante .. "'"))
        for s in p:read("a"):gmatch("%[%s*([%w_]+)") do hay[s:lower()] = true end
        p:close()
        assert(hay.a, "no se pudo leer la distribución")
        for _, e in ipairs(require("atajos").teclas) do
            local t = norm(e.tecla):match("([^+]+)$")
            t = ({ page_up = "prior", page_down = "next" })[t] or t -- así los llama xkb
            assert(hay[t] or t:match("^mouse"), ("%s: «%s» pide Shift o no existe en latam %s"):format(e.accion, t, variante))
        end
    end
end

function pruebas.launcher_coincide()
    local vars = dofile(raiz .. "/caelestia/hypr-vars.lua")
    assert(norm(vars.kbLauncher) == norm(require("atajos").tecla("lanzador")))
end

function pruebas.alternar_lanza_una_vez()
    simular()
    package.loaded.especiales = nil
    local alternar = require("especiales").alternar
    r.ventanas = { { class = "org.mozilla.Thunderbird" } }
    alternar("comunicacion")
    assert(#r.exec == 1 and r.exec[1]:find("whatsapp.sh", 1, true), "debía abrir solo WhatsApp: " .. table.concat(r.exec, ", "))
    assert(r.despachos[1][2] == "comunicacion")
    -- al revés, el special se cierra al abrirse la ventana si el puntero está en la barra
    assert(r.antes_de_lanzar == 1, "lanzó la app antes de mostrar el special")
    alternar("comunicacion")
    assert(#r.exec == 1, "volvió a abrir WhatsApp mientras arrancaba")

    package.loaded.especiales = nil
    alternar = require("especiales").alternar
    r.exec, r.ventanas, r.special = {}, {}, nil
    alternar("musica")
    assert(#r.exec == 1 and r.exec[1] == "pear-desktop", table.concat(r.exec, ", "))
    r.exec, r.special = {}, { name = "special:musica" }
    alternar("musica")
    assert(#r.exec == 0, "al ocultar el special no se abre nada")
    r.special = nil
    alternar("todo")
    assert(#r.exec == 1 and r.exec[1] == "flatpak run com.todoist.Todoist", "Super+Shift+R no abre Todoist")
    assert(r.despachos[#r.despachos][2] == "todo")
end

function pruebas.whatsapp_aislado()
    escribir(tmp .. "/bin/librewolf", '#!/bin/sh\necho "$MOZ_APP_REMOTINGNAME" "$@" >"' .. tmp .. '/args"\n')
    os.execute(("chmod +x '%s/bin/librewolf'; HOME='%s' XDG_DATA_HOME= PATH=\"%s/bin:$PATH\" '%s/shell/bin/whatsapp.sh'"):format(tmp, tmp, tmp, raiz))
    local perfil = tmp .. "/.local/share/whatsapp-web"
    local args = io.open(tmp .. "/args"):read("a")
    for _, x in ipairs({ "whatsapp ", "--profile " .. perfil, "--name whatsapp", "https://web.whatsapp.com" }) do
        assert(args:find(x, 1, true), "falta «" .. x .. "» en: " .. args)
    end
    local js = io.open(perfil .. "/user.js"):read("a")
    assert(js:find('"privacy.sanitize.sanitizeOnShutdown", false', 1, true), "el perfil borraría la sesión al cerrar")
    local modo = io.popen("stat -c %a '" .. perfil .. "'"):read("l")
    assert(modo == "700", "el perfil lo puede leer cualquiera: " .. modo)
end

function pruebas.teclado()
    cargar_lab()
    assert(r.input.kb_layout == "latam" and r.input.kb_variant == "dvorak")
    assert(r.input.resolve_binds_by_sym == true)
    assert(r.input.repeat_delay == 250 and r.input.repeat_rate == 35)
    local n = 0
    for _, d in pairs(r.dispositivos) do
        n = n + 1
        assert(d.kb_layout == "latam" and d.kb_variant == "")
    end
    assert(n == 4, "esperaba 4 excepciones, hay " .. n)
end

function pruebas.colores()
    local archivo = tmp .. "/.cache/hypr-shell/colores.lua"
    os.remove(archivo)
    cargar_lab()
    local base = r.col.active_border
    assert(base:match("^rgba%(%x%x%x%x%x%xe6%)$"), "borde sin color: " .. tostring(base))
    for _, roto in ipairs({ "esto no es lua", "return 5", "return { primary = '); os.exit(' }", "error('x')" }) do
        escribir(archivo, roto)
        cargar_lab()
        assert(r.col.active_border == base, "con «" .. roto .. "» no usó el color de reserva")
    end
    escribir(archivo, "return { primary = 'abcdef' }")
    cargar_lab()
    assert(r.col.active_border == "rgba(abcdefe6)", r.col.active_border)
end

function pruebas.esquema_propio()
    cargar_lab()
    assert(r.env.HYPR_ESQUEMA == tmp .. "/.cache/hypr-shell/esquema.json")
end

local fallos = 0
local nombres = {}
for n in pairs(pruebas) do nombres[#nombres + 1] = n end
table.sort(nombres)
for _, n in ipairs(nombres) do
    local ok, err = pcall(pruebas[n])
    print((ok and "ok    " or "FAIL  ") .. n .. (ok and "" or "\n      " .. tostring(err)))
    if not ok then fallos = fallos + 1 end
end
os.execute("rm -rf '" .. tmp .. "'")
os.exit(fallos == 0)
