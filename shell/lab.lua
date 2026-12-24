-- Entrada del perfil lab: Hyprland --config .../shell/lab.lua
local ESCRITORIO = os.getenv("ESCRITORIO") or (os.getenv("HOME") .. "/Documentos/repos/hyprd4n")
package.path = ESCRITORIO .. "/shell/?.lua;" .. ESCRITORIO .. "/comun/?.lua;" .. package.path

require("nucleo")("lab")
