-- Flappy Chicken: art rules, flight physics, pillars, scoring, fairness and drawing.
colors = {white=1,orange=2,magenta=4,lightBlue=8,yellow=16,lime=32,pink=64,
    gray=128,lightGray=256,cyan=512,purple=1024,blue=2048,brown=4096,green=8192,red=16384,black=32768}
colors.toBlit = function(c)
    for i=0,15 do if 2^i==c then return ("%x"):format(i) end end
    error("Unknown colour")
end
keys = {q=16, backspace=14, up=200, right=205, down=208, left=203, space=57, enter=28, p=25, w=17}
local saved = {}
fs = {
    exists=function(p) return saved[p] ~= nil end,
    open=function(p, mode)
        if mode == "r" then return {readAll=function() return saved[p] end, close=function() end} end
        return {write=function(text) saved[p] = text end, close=function() end}
    end,
}
local sounds = {}
peripheral = {find=function(kind)
    if kind == "speaker" then return {playSound=function(name) sounds[#sounds + 1] = name end} end
end}
local flappy = require("games.flappy")
local ui = require("src.ui_buffer")

local function inkCount(pixel, x1, y1, x2, y2)
    local seen, n = {}, 0
    for y = y1, y2 do
        for x = x1, x2 do
            local c = pixel(x, y)
            if not seen[c] then seen[c], n = true, n + 1 end
        end
    end
    return n
end

-- 1) Art. The chicken moves one pixel at a time, so every column pair must
-- stay within two inks for every window of three rows, sky included.
for name, rows in pairs(flappy.chicken) do
    assert(#rows[1] % 2 == 0, "Chicken width: " .. name)
    local function pixel(x, y)
        local row = rows[y]
        return row and row:sub(x, x) or "."
    end
    for gx = 1, #rows[1], 2 do
        for top = -1, #rows do
            assert(inkCount(pixel, gx, top, gx + 1, top + 2) <= 2,
                ("Chicken %s clashes at column %d, row %d"):format(name, gx, top))
        end
    end
end
-- Pillar textures: two inks per glyph band and one ink down each edge,
-- so a pillar sliding by one pixel never puts three inks in a glyph.
for kind, tex in pairs(flappy.pillars) do
    for part, rows in pairs(tex) do
        assert(#rows == 6, kind .. " " .. part .. " rows")
        local width = part == "cap" and 10 or 8
        for _, row in ipairs(rows) do assert(#row == width, kind .. " " .. part .. " width") end
        for band = 1, 4, 3 do
            local function pixel(x, y) return rows[y]:sub(x, x) end
            assert(inkCount(pixel, 1, band, width, band + 2) <= 2, kind .. " " .. part .. " band inks")
            assert(inkCount(pixel, 1, band, 1, band + 2) == 1, kind .. " " .. part .. " left edge")
            assert(inkCount(pixel, width, band, width, band + 2) == 1, kind .. " " .. part .. " right edge")
        end
    end
end
for band = 1, 4, 3 do
    assert(inkCount(function(x, y) return flappy.groundArt[y]:sub(x, x) end, 1, band, 8, band + 2) <= 2, "Ground band")
end

-- Helpers ---------------------------------------------------------------------
local function fresh()
    local s = flappy.new(true)
    flappy.input(s, "flap")
    assert(s.phase == "playing" and s.vy < 0, "The first tap starts and flaps")
    return s
end
-- Flap just before the chicken reaches the bottom of the next gap.
local function autopilot(s)
    local floor = s.air - 4
    for _, p in ipairs(s.pillars) do
        if p.x + 9 >= s.cx then floor = 3 * (p.top + p.gap) - 1; break end
    end
    if s.y + 8 + s.vy >= floor and s.vy > -1 then flappy.input(s, "flap") end
end

-- 2) Ready screen: the chicken hovers, the timer runs for the animation.
local s = flappy.new(true)
assert(s.phase == "ready" and flappy.delay(s) == flappy.STEP)
for _ = 1, 40 do flappy.step(s) end
assert(s.phase == "ready" and #s.pillars == 0 and math.abs(s.y - s.home) <= 1.5, "Hovering before the first tap")

-- 3) Physics: a flap lifts, gravity pulls back, the ground ends the flight.
s = fresh()
local start = s.y
flappy.step(s); assert(s.y < start, "A flap lifts the chicken")
local apex = s.y
for _ = 1, 8 do flappy.step(s); apex = math.min(apex, s.y) end
assert(start - apex >= 6 and start - apex <= 10, "One flap climbs about seven pixels: " .. (start - apex))
for _ = 1, 60 do flappy.step(s); if s.phase ~= "playing" then break end end
assert(s.phase == "dying" and s.y == s.air - 8 and #s.pillars > 0 and not flappy.hits(s), "Gravity brings the chicken down to the ground")
for _ = 1, 40 do flappy.step(s) end
assert(s.phase == "over" and not flappy.delay(s), "Game over stops the timer")

-- The sky has a ceiling but no way over the pillars.
s = fresh()
for _ = 1, 40 do flappy.input(s, "flap"); flappy.step(s) end
assert(s.y >= -6, "Ceiling")

-- 4) Pillars: hitting one is fatal, the gap is safe and scores a point.
s = fresh()
s.y, s.vy, s.wing = 6, 0, 0
s.pillars = {{x=s.cx - 2, top=2, gap=5, kind="stone"}} -- gap rows 7 to 21
assert(flappy.hits(s), "The head touches the top pillar")
s.y = 7
assert(not flappy.hits(s), "Inside the gap")
s.y = 13
assert(not flappy.hits(s), "Lowest safe row: the feet stand on row 21")
s.y = 14
assert(flappy.hits(s), "The feet touch the bottom pillar")
s.y = 7
s.pillars[1].x = s.cx + 8 -- cap starts one pixel left of the shaft
for y = -6, 30 do s.y = y; assert(not flappy.hits(s), "The beak tip is forgiven") end
s.pillars[1].x = s.cx + 7
s.y = 3
assert(flappy.hits(s), "The cap lip counts")
s.y = 8
assert(not flappy.hits(s), "The cap lip stays inside its own rows")

s = fresh()
s.pillars = {{x=s.cx + 2, top=2, gap=8, kind="log"}}
s.y = 10
for _ = 1, 12 do
    s.vy = 0; s.y = 10
    flappy.step(s)
end
assert(s.phase == "playing" and s.score == 1, "Clearing a pillar scores")
assert(sounds[#sounds] == "entity.experience_orb.pickup", "Scoring sound")

-- Pillars spawn off screen at a steady spacing and scroll one pixel a step.
s = fresh()
for _ = 1, 3 do flappy.step(s) end
local first = s.pillars[1]
assert(first and first.x > s.CW, "First pillar waits off screen")
local x = first.x
flappy.step(s); assert(first.x == x - 1, "One pixel per step")
for _ = 1, 40 do flappy.input(s, s.vy > 0 and s.y > 20 and "flap" or nil); flappy.step(s) end
for i = 2, #s.pillars do
    assert(s.pillars[i].x - s.pillars[i - 1].x == flappy.SPACING, "Pillar spacing")
    assert(math.abs(s.pillars[i].top - s.pillars[i - 1].top) <= 3, "Gaps stay reachable")
end

-- 5) Fair: an autopilot flies far on every Pocket size, and gaps shrink.
for _, size in ipairs({{26, 20}, {22, 14}, {51, 19}}) do
    for seed = 1, 8 do
        math.randomseed(seed)
        s = flappy.new(true)
        local frame = ui.newBuffer(size[1], size[2], colors.white, colors.black)
        frame.actions = {}
        flappy.draw(s, frame)
        flappy.input(s, "flap")
        local minGap = 99
        for _ = 1, 2400 do
            autopilot(s)
            flappy.step(s)
            for _, p in ipairs(s.pillars) do
                minGap = math.min(minGap, p.gap)
                assert(p.top >= 2 and s.bands - p.top - p.gap >= 2, "Both pillars keep their cap")
            end
            if s.phase ~= "playing" then break end
        end
        assert(s.score >= 40, ("Autopilot only scored %d on %dx%d seed %d"):format(s.score, size[1], size[2], seed))
        assert(minGap < 9 or s.bands < 13, "Gaps narrow as the score climbs")
    end
end

-- 6) Best score: saved on game over, loaded on start, a full disk is fine.
s = fresh()
s.score, s.best = 12, 3
s.phase, s.timer, s.y = "dying", 1, s.air - 8
flappy.step(s)
assert(s.phase == "over" and s.newBest and saved["/.flappy_best"] == "12")
assert(flappy.new().best == 12, "Best score loads")
flappy.input(s, "flap"); assert(s.phase == "ready" and s.score == 0 and s.best == 12, "Tap after game over resets")
local realOpen = fs.open
fs.open = function(path, mode)
    if mode == "w" then return {write=function() error("Out of space", 0) end, close=function() end} end
    return realOpen(path, mode)
end
s = fresh()
s.score, s.best, s.phase, s.timer, s.y = 99, 0, "dying", 1, s.air - 8
flappy.step(s)
fs.open = realOpen
assert(s.phase == "over" and s.newBest, "Game over without a writable disk")

-- 7) Pause, taps while dying, and catch-up after server lag.
s = fresh()
flappy.input(s, "pause"); assert(s.phase == "paused" and not flappy.delay(s))
flappy.input(s, "flap"); assert(s.phase == "playing", "A tap resumes")
local clock = s.clock
flappy.tick(s, flappy.STEP); assert(s.clock == clock + 1)
flappy.tick(s, flappy.STEP * 2); assert(s.clock == clock + 3, "Two late steps catch up")
flappy.tick(s, 5); assert(s.clock == clock + 6, "Catch-up is capped")
s.phase = "dying"
local result, redraw = flappy.input(s, "flap")
assert(s.phase == "dying" and redraw == false, "Taps wait while the chicken falls")

-- 8) Drawing: HUD and tap zone fit, every glyph keeps two inks in play.
local function checkCanvas(frame)
    local box = frame.arcadeBox
    for gy = 1, box.height, 3 do
        for gx = 1, box.width, 2 do
            local n = inkCount(function(x, y) return box.canvas[y][x] end, gx, gy, gx + 1, gy + 2)
            assert(n <= 2, ("Colour clash at pixel %d,%d"):format(gx, gy))
        end
    end
end
for _, size in ipairs({{26, 20}, {22, 14}, {51, 19}}) do
    for _, custom in ipairs({true, false}) do
        math.randomseed(size[1])
        s = flappy.new(custom)
        local frame
        local function draw()
            frame = ui.newBuffer(size[1], size[2], colors.white, colors.black, nil, frame)
            frame.actions = {}
            flappy.draw(s, frame)
        end
        draw()
        flappy.input(s, "flap")
        for t = 1, 900 do
            autopilot(s)
            flappy.step(s)
            draw()
            if s.phase == "playing" then checkCanvas(frame) end
        end
        local ids = {}
        for _, zone in ipairs(frame.actions) do ids[zone.id] = zone end
        for _, id in ipairs({"back", "pause", "flap"}) do assert(ids[id], "Missing control " .. id) end
        assert(ids.flap.y == 2 and ids.flap.h == size[2] - 1 and ids.flap.w == size[1], "The whole sky is the tap zone")
        for _, phase in ipairs({"ready", "paused", "over"}) do
            s.phase = phase
            draw()
            for y = 2, size[2] do
                local row = frame.blitRows[y]
                assert(#row[1] == size[1] and #row[2] == size[1] and #row[3] == size[1], "Banner fits row " .. y)
            end
        end
    end
end

-- 9) Through the real arcade loop: space starts, timer ticks fly, q leaves.
local screen = {
    getSize=function() return 26, 20 end, isColor=function() return true end,
    setCursorPos=function() end, blit=function() end,
}
local timers = 0
os = os or {}
os.startTimer = function() timers = timers + 1; return timers end
os.cancelTimer = function() end
os.clock = os.clock or function() return 0 end
local arcade = require("lib.arcade")
local steps = coroutine.wrap(function()
    coroutine.yield("key", keys.space)
    coroutine.yield("timer", timers)
    coroutine.yield("timer", timers)
    coroutine.yield("mouse_click", 1, 10, 10)
    coroutine.yield("timer", timers)
    coroutine.yield("key", keys.q)
end)
local realNew = flappy.new
local live
flappy.new = function(...) live = realNew(...); return live end
os.pullEventRaw = function() return steps() end
arcade.run(screen, flappy)
flappy.new = realNew
assert(live.phase == "playing" and live.clock >= 3 and live.wing > 0, "Keys and taps flap through the arcade loop")

-- 10) The launcher lists all five games above Exit on both Pocket sizes.
for _, size in ipairs({{26, 20}, {22, 14}}) do
    local lastFrame, row = {}, 1
    local menuScreen = {
        getSize=function() return size[1], size[2] end, isColor=function() return true end,
        setCursorBlink=function() end, setTextColor=function() end, setBackgroundColor=function() end,
        clear=function() end, setCursorPos=function(_, y) row = y end,
        blit=function(t) lastFrame[row] = t end,
    }
    term = {current=function() return menuScreen end}
    local function find(text)
        for y = 1, size[2] do
            local x = (lastFrame[y] or ""):find(text, 1, true)
            if x then return x, y end
        end
    end
    local launched
    package.loaded["games.flappy"] = {new=function() launched = true; return {} end,
        draw=function() end, input=function() return "back" end}
    local script = coroutine.create(function()
        local titles, previous = {"CC-Royale", "Minesweeper", "Naga Snake", "Barrel Tower", "Flappy Chicken"}, 1
        local exitX, exitY = assert(find("Exit to shell"))
        for _, title in ipairs(titles) do
            local x, y = find(title)
            assert(x, title .. " missing at " .. size[1] .. "x" .. size[2])
            assert(y > previous and y < exitY, title .. " overlaps")
            previous = y
        end
        local x, y = find("Flappy Chicken")
        coroutine.yield("mouse_click", 1, x, y)
        coroutine.yield("key", keys.q)
        coroutine.yield("mouse_click", 1, exitX, exitY)
    end)
    os.pullEventRaw = function()
        local ok, event, a, b, c = coroutine.resume(script)
        assert(ok, event)
        assert(event, "Launcher did not exit")
        return event, a, b, c
    end
    package.loaded["src.console"] = nil
    require("src.console").run()
    assert(launched, "Tapping Flappy Chicken starts it")
end
package.loaded["games.flappy"] = flappy

print("Flappy Chicken art, physics, pillars, scoring, fairness and drawing passed")
