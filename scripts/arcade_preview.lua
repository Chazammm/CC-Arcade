-- Host-side preview: draw one arcade game state on a cell terminal and dump
-- its blit rows plus active palette for scripts/arcade_preview.py.
-- usage: lua5.4 scripts/arcade_preview.lua <game> <scenario> <out.txt> [w h]
colors = {white=1,orange=2,magenta=4,lightBlue=8,yellow=16,lime=32,pink=64,
    gray=128,lightGray=256,cyan=512,purple=1024,blue=2048,brown=4096,green=8192,red=16384,black=32768}
colors.toBlit = function(c)
    for i=0,15 do if 2^i==c then return ("%x"):format(i) end end
    error("Unknown colour "..tostring(c))
end
keys = {q=16, backspace=14, up=200, right=205, down=208, left=203, space=57}
local name, scenario, out = arg[1], arg[2], arg[3]
local w, h = tonumber(arg[4] or 26), tonumber(arg[5] or 20)
local game = require("games."..name)
local ui = require("src.ui_buffer")
math.randomseed(7)
local s = game.new(true)
local setup = dofile("scripts/preview_scenarios.lua")[name][scenario]
local frame = ui.newBuffer(w, h, colors.white, colors.black)
frame.actions = {}
s = setup(game, s, frame) or s
frame = ui.newBuffer(w, h, colors.white, colors.black, nil, frame)
frame.actions = {}
game.draw(s, frame)
local lines = {}
ui.flush(frame, {setCursorPos=function() end, blit=function(c, f, b)
    local bytes = {}
    for i=1,#c do bytes[i] = ("%02x"):format(c:byte(i)) end
    lines[#lines+1] = table.concat(bytes).." "..f.." "..b
end})
local file = assert(io.open(out, "w"))
for colour, rgb in pairs(game.palette or {}) do
    file:write(("P %s %06x\n"):format(colors.toBlit(colour), rgb))
end
for _, l in ipairs(lines) do file:write(l, "\n") end
file:close()
