local arcade = require("lib.arcade")
local game = {}
local SIDE = 8
local dx, dy = {0, 1, 0, -1}, {-1, 0, 1, 0}
local head = {{"dd555d","d55544","5555f4","d55555","dd00ff","dd00f6"}}
-- The source faces right. Gold eyes and white fangs use neighbouring pixels
-- so they survive the terminal's two-colours-per-character limit.
for i = 2, 4 do
    head[i] = {}
    for y = 1, 6 do
        local row = {}
        for x = 1, 6 do row[x] = head[i-1][7-x]:sub(y, y) end
        head[i][y] = table.concat(row)
    end
end
local faces = {head[4],head[1],head[2],head[3]}
local scales = {"7dddd7","d5555d","d5dd5d","dd55dd","5d55d5","7dddd7"}
local apple = {"77c557","77c577","7ee4e7","e0eeee","eeeeee","7e77e7"}
local stone = {"777777","777787","777777","787777","777777","777777"}
local moss = {"777777","777777","7d7777","777777","777d77","777777"}

local function plantApple(s)
    local occupied, free = {}, {}
    for _, part in ipairs(s.body) do occupied[part] = true end
    for i = 1, SIDE * SIDE do
        if not occupied[i] then free[#free + 1] = i end
    end
    if #free == 0 then s.phase, s.apple = "won", nil
    else s.apple = free[math.random(#free)] end
end

local function reset(s)
    s.body, s.direction, s.turns = {29,28,27}, 2, {}
    s.score, s.phase = 0, "ready"
    plantApple(s)
    return s
end

function game.new() return reset({}) end
game.keys = { [keys.up]=1, [keys.right]=2, [keys.down]=3, [keys.left]=4, [keys.space]="pause" }

function game.input(s, action)
    if action == "new" then reset(s)
    elseif action == "pause" then
        if s.phase == "playing" then s.phase = "paused"
        elseif s.phase == "paused" or s.phase == "ready" then s.phase = "playing" end
    elseif type(action) == "number" and (s.phase == "ready" or s.phase == "playing") then
        local last = s.turns[#s.turns] or s.direction
        if math.abs(action - last) == 2 then return end
        if action ~= last and #s.turns < 2 then s.turns[#s.turns + 1] = action end
        s.phase = "playing"
    end
end

function game.delay(s)
    if s.phase == "playing" then return math.max(0.18, 0.4 - s.score * 0.012) end
end

function game.step(s)
    if s.phase ~= "playing" then return end
    s.direction = table.remove(s.turns, 1) or s.direction
    local first = s.body[1] - 1
    local x = first % SIDE + dx[s.direction]
    local y = math.floor(first / SIDE) + dy[s.direction]
    if x < 0 or y < 0 or x >= SIDE or y >= SIDE then s.phase = "lost"; return end
    local nextHead = 1 + x + y * SIDE
    local grow = nextHead == s.apple
    for i = 1, #s.body - (grow and 0 or 1) do
        if s.body[i] == nextHead then s.phase = "lost"; return end
    end
    if not grow then table.remove(s.body) end
    table.insert(s.body, 1, nextHead)
    if grow then s.score = s.score + 1; plantApple(s) end
end

function game.draw(s, f)
    arcade.button(f, 1, 1, 5, 1, "back", "Menu", colors.gray)
    arcade.text(f, 7, 1, "Apples " .. s.score, colors.lime)
    local over = s.phase == "lost" or s.phase == "won"
    local label = over and "Retry" or s.phase == "playing" and "Pause" or "Play"
    arcade.button(f, f.width - 5, 1, 6, 1, over and "new" or "pause", label, colors.blue)
    local status = {ready="Tap an arrow to start", paused="Paused", lost="Game over", won="Courtyard cleared!"}
    arcade.text(f, 1, 2, status[s.phase] or "", colors.yellow)
    local grid = arcade.grid(f, SIDE, SIDE)
    local function draw(index, sprite)
        arcade.tile(f, grid.x + (index - 1) % SIDE * grid.cw,
            grid.y + math.floor((index - 1) / SIDE) * grid.ch, grid.cw, grid.ch, sprite)
    end
    for i = 1, SIDE * SIDE do draw(i, i % 3 == 0 and moss or stone) end
    if s.apple then draw(s.apple, apple) end
    for i = #s.body, 2, -1 do draw(s.body[i], scales) end
    draw(s.body[1], faces[s.direction])
    for i, button in ipairs({{4,"<"}, {1,"^"}, {3,"v"}, {2,">"}}) do
        local x = math.floor((i - 1) * f.width / 4) + 1
        arcade.button(f, x, f.height - 1, math.floor(i * f.width / 4) - x + 1, 2,
            button[1], button[2], i % 2 == 0 and colors.green or colors.gray)
    end
end

return game
