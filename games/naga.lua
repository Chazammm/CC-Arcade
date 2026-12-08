local arcade = require("lib.arcade")
local game = {}

-- Naga Snake: the Twilight Forest Naga hunts apples in a mossy courtyard.
-- One cell is two terminal characters, four by three Pocket pixels. Every
-- half cell is a single glyph with two inks, so the sprites below render
-- exactly as drawn, without colour clashes between neighbouring cells.
game.palette = {
    [colors.magenta]   = 0x1d3d0c, -- Naga scale outline
    [colors.lightBlue] = 0x377018, -- Naga scales
    [colors.lime]      = 0x9bc21c, -- Naga belly and scale highlights
    [colors.cyan]      = 0xd01f2e, -- Naga eyes
    [colors.red]       = 0xdd1725, -- apple
    [colors.purple]    = 0x8c0f17, -- apple shadow
    [colors.orange]    = 0xff8a92, -- apple shine
    [colors.brown]     = 0x5a3510, -- apple stem
    [colors.green]     = 0x7fb238, -- grass
    [colors.pink]      = 0x6fa02f, -- grass, every other cell
    [colors.lightGray] = 0x8a8a8a, -- stone bricks
    [colors.gray]      = 0x4f4f4f, -- mortar
}
-- Terminals without a custom palette get the nearest standard colours.
local fallbackInk = {
    [colors.magenta]=colors.black, [colors.lightBlue]=colors.green, [colors.cyan]=colors.red,
    [colors.purple]=colors.brown, [colors.orange]=colors.pink, [colors.pink]=colors.lime,
}

local BEST_FILE = "/.naga_best"
local dx, dy = {0, 1, 0, -1}, {-1, 0, 1, 0}

-- Sprites are four by three pixels in blit digits. "g" is the grass of the
-- cell underneath. Each two-pixel-wide half may hold only two colours.
-- Right-facing sprites are mirrored or rotated for the other directions.
local sprites = {
    -- Scaled head with red eyes on both sides and pale fangs at the snout.
    head  = {"3930", "3333", "3930"},
    -- Two scale patterns alternate so the segments read as separate blocks.
    bodyA = {"3533", "3353", "3533"},
    bodyB = {"2332", "3223", "2332"},
    tail  = {"gg32", "3333", "gg32"},
    apple = {"gece", "eeee", "geee"},
}
-- Vertical views of the head and tail, facing up.
local vertical = {
    head  = {"9339", "3333", "3333"},
    tail  = {"3333", "3333", "g33g"},
}

local function mirror(rows)
    local out = {}
    for i, row in ipairs(rows) do out[i] = row:reverse() end
    return out
end
local function flip(rows)
    return {rows[3], rows[2], rows[1]}
end

local art = {}
for name, rows in pairs(sprites) do
    if vertical[name] then
        art[name] = {vertical[name], rows, flip(vertical[name]), mirror(rows)}
    else
        art[name] = {rows, rows, rows, rows}
    end
end

local function loadBest()
    if not fs or not fs.exists(BEST_FILE) then return 0 end
    local file = fs.open(BEST_FILE, "r")
    if not file then return 0 end
    local best = tonumber(file.readAll() or "") or 0
    file.close()
    return best
end

-- A full Pocket disk must not crash the game over screen.
local function saveBest(best)
    if not fs then return end
    pcall(function()
        local file = fs.open(BEST_FILE, "w")
        if file then file.write(tostring(best)); file.close() end
    end)
end

local speaker
local function sound(name, volume, pitch)
    if speaker == nil then
        speaker = peripheral and peripheral.find and peripheral.find("speaker") or false
    end
    if speaker then pcall(speaker.playSound, name, volume or 1, pitch or 1) end
end

local function plantApple(s)
    local occupied, free = {}, {}
    for _, part in ipairs(s.body) do occupied[part] = true end
    for i = 1, s.W * s.H do
        if not occupied[i] then free[#free + 1] = i end
    end
    if #free == 0 then s.phase, s.apple = "won", nil
    else s.apple = free[math.random(#free)] end
end

local function reset(s, W, H)
    s.W, s.H = W or s.W, H or s.H
    local y, x = math.floor(s.H / 2), math.floor(s.W / 2)
    local head = y * s.W + x + 1
    s.body, s.direction, s.turns = {head, head - 1, head - 2}, 2, {}
    s.score, s.phase, s.newBest = 0, "ready", false
    plantApple(s)
    return s
end

function game.new(customPalette)
    return reset({customPalette=customPalette, best=loadBest()}, 12, 15)
end

game.keys = {
    [keys.up]=1, [keys.right]=2, [keys.down]=3, [keys.left]=4,
    [keys.w or -1]=1, [keys.d or -2]=2, [keys.s or -3]=3, [keys.a or -4]=4,
    [keys.space]="pause", [keys.enter or -5]="pause",
}

function game.input(s, action)
    if action == "new" then reset(s)
    elseif action == "pause" then
        if s.phase == "playing" then s.phase = "paused"
        elseif s.phase == "paused" or s.phase == "ready" then s.phase = "playing"
        elseif s.phase == "lost" or s.phase == "won" then reset(s) end
    elseif type(action) == "number" then
        if s.phase == "lost" or s.phase == "won" then return nil, false end
        local last = s.turns[#s.turns] or s.direction
        -- Reversing into the neck is ignored instead of ending the round.
        if action == last or action % 4 == (last + 2) % 4 then
            if s.phase ~= "playing" then s.phase = "playing"; return end
            return nil, false
        end
        if #s.turns < 2 then s.turns[#s.turns + 1] = action end
        s.phase = "playing"
    end
end

function game.swipe(dxCells, dyCells)
    -- Terminal characters are taller than they are wide.
    local x, y = dxCells * 2, dyCells * 3
    if math.max(math.abs(x), math.abs(y)) < 3 then return end
    if math.abs(x) > math.abs(y) then return x > 0 and 2 or 4 end
    return y > 0 and 3 or 1
end

-- Start calm and speed up with every apple, down to ten moves a second.
function game.delay(s)
    if s.phase == "playing" then return math.max(0.1, 0.25 - s.score * 0.006) end
end

local function lose(s)
    s.phase = "lost"
    if s.score > s.best then
        s.best, s.newBest = s.score, true
        saveBest(s.best)
    end
    sound("entity.player.hurt", 1, 0.8)
end

function game.step(s)
    if s.phase ~= "playing" then return end
    s.direction = table.remove(s.turns, 1) or s.direction
    local x, y = (s.body[1] - 1) % s.W + dx[s.direction], math.floor((s.body[1] - 1) / s.W) + dy[s.direction]
    if x < 0 or y < 0 or x >= s.W or y >= s.H then return lose(s) end
    local head = y * s.W + x + 1
    local grow = head == s.apple
    -- The tail moves away this step unless the Naga is growing.
    for i = 1, grow and #s.body or #s.body - 1 do
        if s.body[i] == head then return lose(s) end
    end
    if not grow then table.remove(s.body) end
    table.insert(s.body, 1, head)
    if grow then
        s.score = s.score + 1
        sound("entity.generic.eat", 1, 0.9 + math.random() * 0.3)
        plantApple(s)
        if s.phase == "won" then
            if s.score > s.best then s.best, s.newBest = s.score, true; saveBest(s.best) end
            sound("entity.player.levelup")
        end
    end
end

local function ink(s, colour)
    if s.customPalette then return colour end
    return fallbackInk[colour] or colour
end

local function stamp(s, box, px, py, rows, grass)
    for y = 0, 2 do
        local row, line = rows[y + 1], box.canvas[py + y]
        for x = 0, 3 do
            local digit = row:sub(x + 1, x + 1)
            line[px + x] = digit == "g" and grass or ink(s, 2 ^ tonumber(digit, 16))
        end
    end
end

-- Mossy stone bricks around the courtyard, one glyph per brick face.
local function wall(s, box, cx, cy, mossy)
    local px, py = cx * 2 - 1, cy * 3 - 2
    local stoneInk, mortar = ink(s, colors.lightGray), ink(s, colors.gray)
    local second = mossy and ink(s, colors.pink) or mortar
    for y = 0, 2 do
        for x = 0, 1 do
            local seam = y == 2 or (x == (cy % 2) and y < 2)
            box.canvas[py + y][px + x] = seam and second or stoneInk
        end
    end
end

local function layout(f)
    local header = 1
    local controls = f.height >= 16 and 2 or 1
    local rows = f.height - header - controls
    local W = math.floor((f.width - 2) / 2)
    local H = rows - 2
    return {header=header, controls=controls, rows=rows, W=W, H=H,
        left=1 + math.floor((f.width - 2 * W) / 2)}
end

local function cellPixel(L, index, W)
    local x, y = (index - 1) % W, math.floor((index - 1) / W)
    return (L.left + 2 * x - 1) * 2 + 1, (y + 1) * 3 + 1
end

local function paint(s, box, f, L)
    local grassA, grassB = ink(s, colors.green), ink(s, colors.pink)
    for py = 1, box.height do
        local line = box.canvas[py]
        for px = 1, box.width do line[px] = colors.black end
    end
    local function grassAt(index)
        local x, y = (index - 1) % s.W, math.floor((index - 1) / s.W)
        return (x + y) % 2 == 0 and grassA or grassB
    end
    -- Courtyard floor and walls.
    for cy = 1, s.H + 2 do
        for cx = L.left - 1, L.left + 2 * s.W do
            local border = cy == 1 or cy == s.H + 2 or cx == L.left - 1 or cx == L.left + 2 * s.W
            if border then wall(s, box, cx, cy, (cx * 7 + cy * 3) % 5 == 0) end
        end
    end
    for index = 1, s.W * s.H do
        local px, py = cellPixel(L, index, s.W)
        local grass = grassAt(index)
        for y = 0, 2 do
            local line = box.canvas[py + y]
            for x = 0, 3 do line[px + x] = grass end
        end
    end
    if s.apple then
        local px, py = cellPixel(L, s.apple, s.W)
        stamp(s, box, px, py, art.apple[1], grassAt(s.apple))
    end
    -- Each segment faces the one in front of it.
    for i = #s.body, 1, -1 do
        local index = s.body[i]
        local facing = s.direction
        if i > 1 then
            local delta = s.body[i - 1] - index
            facing = delta == -s.W and 1 or delta == s.W and 3 or delta == -1 and 4 or 2
        end
        local sprite
        if i == 1 then sprite = art.head
        elseif i == #s.body then sprite = art.tail
        else sprite = i % 2 == 0 and art.bodyA or art.bodyB end
        local px, py = cellPixel(L, index, s.W)
        stamp(s, box, px, py, sprite[facing], grassAt(index))
    end
end

local status = {lost="Game over", won="Courtyard full!"}
local buttons = {{4, "<"}, {1, "^"}, {3, "v"}, {2, ">"}}

local function banner(f, y, text, fg, bg)
    text = " " .. text .. " "
    local x = math.max(1, math.floor((f.width - #text) / 2) + 1)
    local row = f.blitRows[y]
    local first, last = x - 1, x + #text
    row[1] = row[1]:sub(1, first) .. text .. row[1]:sub(last)
    row[2] = row[2]:sub(1, first) .. string.rep(colors.toBlit(fg), #text) .. row[2]:sub(last)
    row[3] = row[3]:sub(1, first) .. string.rep(colors.toBlit(bg), #text) .. row[3]:sub(last)
end

function game.draw(s, f)
    local L = layout(f)
    if s.W ~= L.W or s.H ~= L.H then reset(s, L.W, L.H) end
    local box = arcade.canvas(f, L.header + 1, L.rows)
    paint(s, box, f, L)
    box:render()
    local middle = L.header + math.floor(L.rows / 2)
    if s.phase == "ready" then
        banner(f, middle + 2, "Swipe or tap arrows", colors.white, colors.gray)
        if s.best > 0 then banner(f, middle + 3, "Best: " .. s.best, colors.yellow, colors.gray) end
    elseif s.phase == "paused" then
        banner(f, middle, "Paused", colors.yellow, colors.gray)
    elseif s.phase == "lost" or s.phase == "won" then
        banner(f, middle - 1, status[s.phase], colors.white, colors.red)
        banner(f, middle, (s.newBest and "New best: " or "Apples: ") .. s.score, colors.yellow, colors.gray)
        if not s.newBest then banner(f, middle + 1, "Best: " .. s.best, colors.lightGray, colors.gray) end
    end
    arcade.zone(f, 1, L.header + 1, f.width, L.rows, "swipe")
    arcade.button(f, 1, 1, 4, 1, "back", "Menu", colors.gray)
    local over = s.phase == "lost" or s.phase == "won"
    local label = over and "Retry" or s.phase == "playing" and "Pause" or "Play"
    arcade.text(f, 6, 1, "Apples " .. s.score, s.phase == "playing" and colors.lime or colors.yellow)
    local right = f.width - #label - 1
    arcade.button(f, right + 1, 1, #label + 1, 1, over and "new" or "pause", label, colors.blue)
    for i, button in ipairs(buttons) do
        local left = math.floor((i - 1) * f.width / 4) + 1
        arcade.button(f, left, f.height - L.controls + 1, math.floor(i * f.width / 4) - left + 1, L.controls,
            button[1], button[2], i % 2 == 0 and colors.green or colors.gray)
    end
end

return game
