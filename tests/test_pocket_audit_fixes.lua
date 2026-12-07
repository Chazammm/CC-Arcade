-- Regressions from the 2026-12-07 Pocket audit: a new Minesweeper field must
-- not keep TNT caps from the previous round, and the launcher must show why
-- a game closed instead of a generic notice.
colors = {white=1,orange=2,magenta=4,lightBlue=8,yellow=16,lime=32,pink=64,
    gray=128,lightGray=256,cyan=512,purple=1024,blue=2048,brown=4096,green=8192,red=16384,black=32768}
colors.toBlit = function(c)
    for i=0,15 do if 2^i==c then return ("%x"):format(i) end end
    error("Unknown colour")
end
keys = {q=16, backspace=14, up=200, right=205, down=208, left=203, space=57}
package.path = "./?.lua;" .. package.path

local ui = require("src.ui_buffer")
local mines = require("games.minesweeper")

local function draw(state, frame, width, height)
    frame = ui.newBuffer(width, height, colors.white, colors.black, nil, frame)
    frame.actions = {}
    mines.draw(state, frame)
    local rows = {}
    for y = 1, height do
        local line = frame.blitRows[y]
        rows[y] = line and table.concat(line, "|") or ""
    end
    return frame, rows
end

-- 1) TNT in the top and bottom rows paints the seams outside the field.
for _, size in ipairs({{26, 20}, {22, 14}, {39, 26}}) do
    local width, height = size[1], size[2]
    local state = mines.new(true)
    state.result, state.mines, state.numbers = "Hit TNT", {[3]=true, [60]=true}, {}
    for i = 1, 64 do state.numbers[i] = 0 end
    local frame = draw(state, nil, width, height)
    mines.input(state, "new")
    local _, reused = draw(state, frame, width, height)
    local _, fresh = draw(state, nil, width, height)
    for y = 1, height do
        assert(reused[y] == fresh[y],
            ("New field kept old TNT pixels on row %d at %dx%d"):format(y, width, height))
    end
end

-- 2) The launcher names the failure of a game that crashed.
local w, h = 26, 20
local rows = {}
local screen = {
    getSize=function() return w, h end, isColor=function() return true end,
    setCursorBlink=function() end, setTextColor=function() end,
    setBackgroundColor=function() end, clear=function() rows = {} end,
    setCursorPos=function() end,
    blit=function(t) rows[#rows + 1] = t end,
}
local lastFrame = {}
screen.setCursorPos = function(_, y) screen.row = y end
screen.blit = function(t) lastFrame[screen.row] = t end
term = {current=function() return screen end}
os.startTimer = function() return 1 end
os.cancelTimer = function() end
package.loaded["games.naga"] = {
    new=function() return {} end,
    draw=function() error("games/naga.lua:7: boom", 0) end,
}
local function find(text)
    for y = 1, h do
        local x = (lastFrame[y] or ""):find(text, 1, true)
        if x then return x, y end
    end
end
local script = coroutine.create(function()
    local x, y = assert(find("Naga Snake"))
    coroutine.yield("mouse_click", 1, x, y)
    assert(find("Error: games/naga.lua:7:"), "Launcher must show the error text")
    assert(find("boom"), "Launcher must show the whole short message")
    x, y = assert(find("Exit to shell"))
    coroutine.yield("mouse_click", 1, x, y)
end)
os.pullEventRaw = function()
    local ok, event, a, b, c = coroutine.resume(script)
    assert(ok, event)
    assert(event, "Launcher did not exit")
    return event, a, b, c
end
require("src.console").run()

print("Pocket audit regressions passed")
