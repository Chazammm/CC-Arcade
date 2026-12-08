-- Game states rendered by scripts/arcade_preview.lua.
local scenarios = {minesweeper={}, naga={}, tower={}, flappy={}}
function scenarios.minesweeper.lost(game, s)
    game.input(s, 20)
    for i = 1, 64 do if s.open[i] == nil and not s.mines[i] and i % 5 == 0 then game.input(s, i, true) end end
    for i = 1, 64 do if s.mines[i] then game.input(s, i); break end end
end
function scenarios.minesweeper.playing(game, s)
    game.input(s, 20)
    local flagged = 0
    for i = 1, 64 do
        if s.mines[i] and flagged < 4 then game.input(s, i, true); flagged = flagged + 1 end
    end
end
local function path(game, s, frame, moves, phase)
    game.draw(s, frame)
    s.phase = "playing"
    for _, m in ipairs(moves) do
        if type(m) == "number" then game.input(s, m) end
        game.step(s)
    end
    s.phase = phase or s.phase
end
function scenarios.naga.ready(game, s, frame) game.draw(s, frame) end
function scenarios.naga.playing(game, s, frame)
    game.draw(s, frame)
    s.body = {}
    local W = s.W
    local cells = {{6,4},{5,4},{4,4},{3,4},{3,5},{3,6},{3,7},{4,7},{5,7},{6,7},{7,7},{8,7},{8,8},{8,9},{8,10}}
    for _, c in ipairs(cells) do s.body[#s.body+1] = c[2]*W + c[1] + 1 end
    s.direction, s.phase, s.score, s.apple = 2, "playing", 12, 4*W + 9 + 1
end
function scenarios.naga.lost(game, s, frame)
    scenarios.naga.playing(game, s, frame)
    s.phase, s.newBest = "lost", true
end
function scenarios.tower.ready(game, s, frame) game.draw(s, frame) end
function scenarios.tower.playing(game, s)
    game.input(s, "pause")
    math.randomseed(3)
    for _ = 1, 260 do
        game.step(s)
        if s.phase ~= "playing" then s.phase = "playing" end
    end
    s.steve.x, s.steve.feet, s.steve.dir, s.steve.fall, s.steve.jump = 15, 12, 1, 0, 0
    s.steve.onLadder, s.steve.walk = nil, 0
    s.steve.sword = 100
    s.cubes = {{x=8, row=16, dx=1}}
    s.heldBarrel = true
end
function scenarios.tower.stage2(game, s)
    game.startStage(s, 2)
    s.phase = "playing"
    math.randomseed(5)
    for _ = 1, 400 do
        game.step(s)
        if s.phase ~= "playing" then s.phase = "playing" end
    end
    s.steve.x, s.steve.feet, s.steve.onLadder, s.steve.fall, s.steve.jump = 20, 11, {top=9, bottom=13, x=20}, 0, 0
    s.steve.sword = nil
end
function scenarios.tower.cleared(game, s)
    game.input(s, "pause")
    s.steve.x, s.steve.feet, s.steve.onLadder = 11, 4, {top=3, bottom=7, x=11}
    s.steve.climb = -1
    for _ = 1, 3 do game.step(s) end
end
function scenarios.flappy.ready(game, s, frame)
    game.draw(s, frame)
    for _ = 1, 9 do game.step(s) end
end
-- Fly a few pillars on autopilot: flap just before the chicken reaches
-- the bottom of the next gap.
local function autopilot(game, s, ticks)
    game.input(s, "flap")
    for _ = 1, ticks do
        local floor = s.air - 4
        for _, p in ipairs(s.pillars) do
            if p.x + 9 >= s.cx then floor = 3 * (p.top + p.gap) - 1; break end
        end
        if s.y + 8 + s.vy >= floor and s.vy > -1 then game.input(s, "flap") end
        game.step(s)
        if s.phase ~= "playing" then break end
    end
end
function scenarios.flappy.playing(game, s, frame)
    game.draw(s, frame)
    autopilot(game, s, 140)
end
function scenarios.flappy.over(game, s, frame)
    game.draw(s, frame)
    autopilot(game, s, 130)
    s.best = 23
    game.input(s, "flap")
    for _ = 1, 4 do game.step(s) end
    s.vy = 0
    s.y = s.y - 6
    s.phase = "dying"
    for _ = 1, 60 do game.step(s) end
end
return scenarios
