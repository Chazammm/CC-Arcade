-- Barrel Tower: stage geometry, art, movement, barrels, scoring and drawing.
colors = {white=1,orange=2,magenta=4,lightBlue=8,yellow=16,lime=32,pink=64,
    gray=128,lightGray=256,cyan=512,purple=1024,blue=2048,brown=4096,green=8192,red=16384,black=32768}
colors.toBlit = function(c)
    for i=0,15 do if 2^i==c then return ("%x"):format(i) end end
    error("Unknown colour")
end
keys = {q=16, backspace=14, up=200, right=205, down=208, left=203, space=57}
local saved = {}
fs = {
    exists=function(p) return saved[p] ~= nil end,
    open=function(p, mode)
        if mode == "r" then return {readAll=function() return saved[p] end, close=function() end} end
        return {write=function(text) saved[p] = text end, close=function() end}
    end,
}
local tower = require("games.tower")
local ui = require("src.ui_buffer")
math.randomseed(11)

local function solidAt(map, x, y) return y > #map or map[y]:sub(x, x) == "=" end

-- 1) Stage geometry: every ladder joins two girders, every actor stands on one.
for index, stage in ipairs(tower.stages) do
    assert(#stage.map == 17, "Stage rows")
    for _, row in ipairs(stage.map) do assert(#row == 26 and not row:find("[^=Hh%.]"), "Stage row: " .. row) end
    local ladders = tower.findLadders(stage.map)
    assert(#ladders >= 6, "Stage " .. index .. " ladders")
    for _, l in ipairs(ladders) do
        assert(stage.map[l.top + 1]:sub(l.x + 1, l.x + 1) == (l.broken and "h" or "H"), "Ladders are two wide")
        assert(solidAt(stage.map, l.x, l.top) and solidAt(stage.map, l.x, l.bottom),
            ("Stage %d ladder at %d must join girders"):format(index, l.x))
    end
    local function standing(x, feet) return solidAt(stage.map, x, feet) or solidAt(stage.map, x + 1, feet) end
    assert(standing(stage.start[1], stage.start[2]), "Steve starts on a girder")
    assert(standing(stage.alex[1], stage.alex[2]) and stage.alex[2] == stage.goal, "Alex waits on the goal")
    assert(standing(stage.zombie[1], stage.zombie[2]), "The zombie stands on the top girder")
    assert(standing(stage.zombie[1] - 2, stage.zombie[2]), "Barrels land on the top girder")
    for _, sword in ipairs(stage.swords) do assert(standing(sword[1], sword[2] + 2), "Swords hang above a girder") end
end

-- 2) Art: two inks per 2x3 glyph, so the Pocket shows every sprite exactly.
for name, rows in pairs(tower.art) do
    assert(#rows % 3 == 0 and #rows[1] % 2 == 0, "Sprite fills whole glyphs: " .. name)
    for gy = 1, #rows, 3 do
        for gx = 1, #rows[1], 2 do
            local inks, n = {}, 0
            for y = gy, gy + 2 do
                for x = gx, gx + 1 do
                    local c = rows[y]:sub(x, x)
                    if not inks[c] then inks[c], n = true, n + 1 end
                end
            end
            assert(n <= 2, "Sprite glyph with more than two inks: " .. name)
        end
    end
end

-- Helpers ---------------------------------------------------------------------
local function fresh(stage)
    local s = tower.new(true)
    if stage then tower.startStage(s, stage) end
    tower.input(s, "pause")
    assert(s.phase == "playing")
    return s
end
local function calm(s) s.throwTimer = 1e9 end
local function run(s, ticks, until_)
    for _ = 1, ticks do
        calm(s)
        tower.step(s)
        if until_ and until_(s) then return true end
    end
    return false
end
local function walkTo(s, x)
    local p = s.steve
    if p.x == x then return end
    tower.input(s, x > p.x and "holdRight" or "holdLeft")
    assert(run(s, 200, function() return p.x == x end), "Could not reach column " .. x)
    tower.input(s, "releaseX")
end
local function climb(s, action)
    local p = s.steve
    tower.input(s, action)
    assert(p.onLadder, "Steve must grab the ladder at " .. p.x .. "," .. p.feet)
    assert(run(s, 200, function() return not p.onLadder end), "Climb never finished")
end

-- Jump in a direction and wait until Steve stands again.
local function leap(s, direction)
    local p = s.steve
    tower.input(s, direction > 0 and "holdRight" or "holdLeft")
    tower.input(s, "jump")
    assert(p.jump > 0, "Jump starts on the girder")
    tower.input(s, "releaseX")
    assert(run(s, 40, function() return p.jump == 0 and p.fall == 0 and s.map[p.feet] and
        (s.map[p.feet]:sub(p.x, p.x) == "=" or s.map[p.feet]:sub(p.x + 1, p.x + 1) == "=") end))
end

-- 3) Climb the whole first stage: right along the bottom, left along the
-- middle girder, then up to Alex.
local s = fresh()
calm(s)
assert(not tower.delay(tower.new(true)), "The timer waits on the ready screen")
walkTo(s, 21); assert(s.steve.feet == 16, "Steve walks up the girder step")
climb(s, "up"); assert(s.steve.feet == 12)
walkTo(s, 4); assert(s.steve.feet == 11)
climb(s, "up"); assert(s.steve.feet == 7)
walkTo(s, 11)
local before = s.bonus
climb(s, "up")
tower.step(s)
assert(s.phase == "cleared" and s.score == before, "Reaching Alex banks the bonus")
run(s, 60, function() return s.phase == "playing" end)
assert(s.stageIndex == 2 and s.phase == "playing", "Second stage follows")

-- 4) The second stage needs a jump over each of the two gaps.
s = fresh(2)
walkTo(s, 23); climb(s, "up"); assert(s.steve.feet == 13)
walkTo(s, 10); leap(s, -1)
assert(s.phase == "playing" and s.steve.feet == 13 and s.steve.x <= 6, "Jumping clears the left gap")
walkTo(s, 2); climb(s, "up"); assert(s.steve.feet == 9)
walkTo(s, 15); leap(s, 1)
assert(s.phase == "playing" and s.steve.feet == 9 and s.steve.x >= 19, "Jumping clears the right gap")
walkTo(s, 19); climb(s, "up"); assert(s.steve.feet == 5)
walkTo(s, 9)
-- The ladder two columns away is reached by stepping over, not by a jump.
tower.input(s, "up")
assert(s.steve.onLadder and s.steve.x == 9)
tower.step(s); tower.step(s)
assert(s.steve.x == 8 and s.steve.feet == 5, "Steve steps sideways onto the ladder")
assert(run(s, 60, function() return s.phase == "cleared" end), "Alex reached")

-- 5) Falling through the gap is fatal; dying costs a life and restarts.
s = fresh(2)
s.steve.x, s.steve.feet = 15, 9
tower.input(s, "right")
run(s, 40, function() return s.phase ~= "playing" end)
assert(s.phase == "dying" and s.cause == "Fell too far")
run(s, 40, function() return s.phase == "ready" end)
assert(s.lives == 2 and s.steve.x == 4 and s.steve.feet == 17, "Restart at the bottom")

-- 6) Barrels: collision, jumping over one, ladders and the cauldron.
s = fresh(2)
local p = s.steve
s.barrels = {{x=p.x + 2, row=16, dx=-1, state="roll"}}
s.barrelPace = 1
run(s, 10, function() return s.phase ~= "playing" end)
assert(s.phase == "dying" and s.cause == "Hit by a barrel")

s = fresh(2)
p = s.steve
p.x = 12
s.barrels = {{x=p.x + 4, row=16, dx=-1, state="roll"}}
tower.input(s, "jump")
run(s, 12)
assert(s.phase == "playing" and s.score == 100, "Jumping a barrel scores 100")
assert(s.barrels[1].x < p.x, "The barrel rolled underneath")

s = fresh(1)
s.barrels = {{x=4, row=16, dx=-1, state="roll", tnt=true}}
s.steve.x, s.steve.feet = 22, 16
run(s, 20, function() return #s.barrels == 0 end)
assert(#s.barrels == 0 and #s.cubes == 1, "TNT in the lava cauldron releases a magma cube")

-- A barrel that drops off a girder end lands below and keeps rolling.
s = fresh(1)
s.steve.x, s.steve.feet = 22, 16
s.barrels = {{x=3, row=6, dx=-1, state="roll"}}
math.randomseed(1)
local landed
run(s, 60, function()
    local b = s.barrels[1]
    if b and b.state == "roll" and b.row == 10 then landed = true end
    return landed
end)
assert(landed, "Barrel lands on the second girder")

-- Barrels take ladders down, even broken ones.
local seenLadder = {}
for seed = 1, 30 do
    math.randomseed(seed)
    s = fresh(1)
    s.steve.x, s.steve.feet = 3, 17
    s.throwTimer = 1
    for _ = 1, 400 do
        tower.step(s)
        if s.phase ~= "playing" then s.phase = "playing" end
        for _, b in ipairs(s.barrels) do if b.state == "ladder" then seenLadder[b.ladder.broken and "broken" or "full"] = true end end
    end
end
assert(seenLadder.full and seenLadder.broken, "Barrels use full and broken ladders")

-- 7) The diamond sword smashes barrels and still lets Steve jump and climb.
s = fresh(1)
local sword = s.swords[1]
s.steve.x, s.steve.feet = sword.x, sword.y + 2
tower.step(s)
assert(s.steve.sword and #s.swords == 1, "Picking up the sword")
tower.input(s, "jump")
assert(s.steve.jump > 0, "Jumping with the sword")
run(s, 20, function() return s.steve.jump == 0 and s.steve.fall == 0 and s.steve.feet == 11 end)
s.steve.x = 6
s.barrels = {{x=s.steve.x - 3, row=s.steve.feet - 1, dx=1, state="roll"}}
s.barrelPace = 1
run(s, 6, function() return #s.barrels == 0 end)
assert(#s.barrels == 0 and s.phase == "playing" and s.score >= 300, "Sword smashes the barrel")
local scored = s.score
tower.input(s, "up")
assert(s.steve.onLadder, "Climbing with the sword")
run(s, 12, function() return s.steve.x == 4 and s.steve.feet == 10 end)
assert(s.steve.feet == 10 and s.steve.sword, "Steve climbs while holding the sword")
s.barrels = {{x=4, row=s.steve.feet - 5, dx=1, state="fall"}}
run(s, 6, function() return #s.barrels == 0 end)
assert(#s.barrels == 0 and s.phase == "playing" and s.score > scored, "Sword smashes a barrel above the ladder")
local frame = ui.newBuffer(26, 20, colors.white, colors.black); frame.actions = {}
tower.draw(s, frame)
s.steve.sword = 1
tower.step(s)
assert(not s.steve.sword, "The sword wears off")

-- 8) Inputs: touch buttons latch, held keys stop on release.
s = fresh(1)
tower.input(s, "right"); assert(s.steve.walk == 1)
tower.input(s, "right"); assert(s.steve.walk == 0, "Second tap stops")
tower.input(s, "holdLeft"); tower.input(s, "holdLeft"); assert(s.steve.walk == -1, "Key repeat keeps walking")
tower.input(s, "releaseX"); assert(s.steve.walk == 0)
tower.input(s, "pause"); assert(s.phase == "paused" and not tower.delay(s))
tower.input(s, "releaseX"); assert(s.phase == "paused", "Releasing a key does not unpause")
tower.input(s, "jump"); assert(s.phase == "playing")

-- Touch: a long press walks only while held, a tap keeps walking.
s = fresh(1)
tower.input(s, "right")
assert(tower.release(s, "right", 0.1) == nil, "A tap latches")
local let = tower.release(s, "right", 0.8)
tower.input(s, let); assert(s.steve.walk == 0, "Letting go of a held button stops")
assert(tower.release(s, "jump", 1) == nil)
-- Releasing the climb key at the bottom of a ladder lets go of it.
s.steve.x, s.steve.feet = 21, 16
tower.input(s, "holdUp"); assert(s.steve.onLadder)
tower.input(s, "releaseUp"); tower.step(s)
assert(not s.steve.onLadder, "Steve lets go at the ladder end")
tower.input(s, "right"); assert(s.steve.walk == 1)

-- 9) Out of time, then game over records the best score.
s = fresh(1)
s.bonus = 100
run(s, 40)
assert(s.phase == "dying" and s.cause == "Out of time")
s.lives, s.score = 1, 4200
run(s, 40)
assert(s.phase == "over" and s.newBest and saved["/.tower_best"] == "4200")
assert(tower.new().best == 4200, "Best score loads")
tower.input(s, "right"); assert(s.phase == "over", "Buttons wait for New after game over")
tower.input(s, "new"); assert(s.phase == "ready" and s.score == 0 and s.lives == 3)

-- 9b) Walking into the Mutant Zombie costs a life.
s = fresh(1)
s.steve.x, s.steve.feet = 18, 6
tower.input(s, "right")
run(s, 20, function() return s.phase ~= "playing" end)
assert(s.phase == "dying" and s.cause == "Caught by the zombie", "Touching the zombie is fatal")

-- 9c) Keyboard rollover: releasing one arrow while the other is still held
-- turns Steve around instead of stopping him.
s = fresh(1)
tower.input(s, "holdRight"); tower.input(s, "holdLeft")
assert(s.steve.walk == -1)
tower.input(s, "releaseRight"); assert(s.steve.walk == -1, "Releasing the other arrow keeps walking")
tower.input(s, "holdRight"); tower.input(s, "releaseRight")
assert(s.steve.walk == -1 and s.steve.dir == -1, "Left is still held, Steve turns back")
tower.input(s, "releaseLeft"); assert(s.steve.walk == 0, "All arrows released")
tower.input(s, "pause"); tower.input(s, "holdLeft"); tower.input(s, "pause")
tower.input(s, "releaseLeft"); tower.input(s, "pause")
tower.input(s, "holdRight"); tower.input(s, "releaseRight")
assert(s.steve.walk == 0, "A key released while paused is not remembered as held")

-- 9d) A full disk does not crash the game over screen.
local realOpen = fs.open
fs.open = function(path, mode)
    if mode == "w" then return {write=function() error("Out of space", 0) end, close=function() end} end
    return realOpen(path, mode)
end
s = fresh(1)
s.lives, s.score, s.best = 1, 99999, 0
s.phase, s.timer = "dying", 1
tower.step(s)
fs.open = realOpen
assert(s.phase == "over" and s.newBest, "Game over without a writable disk")

-- 10) Drawing: the HUD and controls fit, and every glyph on the canvas holds
-- at most two inks in busy scenes on both Pocket sizes.
local function checkCanvas(frame)
    local box = frame.arcadeBox
    for gy = 1, box.height, 3 do
        for gx = 1, box.width, 2 do
            local inks, n = {}, 0
            for y = gy, gy + 2 do
                for x = gx, gx + 1 do
                    local c = box.canvas[y][x]
                    if not inks[c] then inks[c], n = true, n + 1 end
                end
            end
            assert(n <= 2, ("Colour clash at pixel %d,%d"):format(gx, gy))
        end
    end
end
for _, size in ipairs({{26, 20}, {22, 14}, {51, 19}}) do
    for stage = 1, 2 do
        math.randomseed(stage * 7)
        s = fresh(stage)
        s.steve.walk = 1
        for t = 1, 300 do
            tower.step(s)
            if s.phase ~= "playing" then s.phase = "playing" end
            if t == 100 then s.cubes = {{x=8, row=16, dx=1}}; s.steve.sword = 60 end
            if t % 50 == 0 then
                local frame = ui.newBuffer(size[1], size[2], colors.white, colors.black)
                frame.actions = {}
                tower.draw(s, frame)
                checkCanvas(frame)
                local ids = {}
                for _, zone in ipairs(frame.actions) do ids[zone.id] = zone end
                for _, id in ipairs({"back", "pause", "left", "right", "up", "down", "jump"}) do
                    assert(ids[id], "Missing control " .. id)
                end
                assert(ids.jump.y + ids.jump.h - 1 == size[2] and ids.jump.x + ids.jump.w - 1 == size[1])
            end
        end
    end
end

-- 11) Through the real arcade loop: key presses and key releases.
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
    coroutine.yield("key", keys.right)
    coroutine.yield("timer", timers)
    coroutine.yield("timer", timers)
    coroutine.yield("key_up", keys.right)
    coroutine.yield("key", keys.q)
end)
local realTower = tower.new
local live
tower.new = function(...) live = realTower(...); return live end
os.pullEventRaw = function() return steps() end
arcade.run(screen, tower)
tower.new = realTower
assert(live.steve.x == live.stage.start[1] + 1 and live.steve.walk == 0, "Held key walks, release stops")

print("Barrel Tower stages, art, climbing, jumping, barrels, sword, timer and drawing passed")
