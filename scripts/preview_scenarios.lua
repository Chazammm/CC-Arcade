-- Game states rendered by scripts/arcade_preview.lua.
local scenarios = {minesweeper={}, naga={}}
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
return scenarios
