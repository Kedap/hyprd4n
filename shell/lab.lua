-- Entrada del perfil lab: Hyprland --config .../shell/lab.lua
local ESCRITORIO = debug.getinfo(1, "S").source:match("^@(.*)/shell/[^/]+$")
package.path = ESCRITORIO .. "/shell/?.lua;" .. ESCRITORIO .. "/comun/?.lua;" .. package.path

require("nucleo")("lab")
