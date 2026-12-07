local arcade = require("lib.arcade")
local game = {width=40, height=32}

-- Use spare terminal inks for the Naga alone. The fruit, courtyard and
-- buttons retain the player's colours. The fallback runs on plain blitters.
game.palette = {
    [colors.purple] = 0x30472e,    -- shadow between the blocks
    [colors.magenta] = 0x52753a,   -- mossy scales
    [colors.cyan] = 0x91aa52,      -- olive highlights
    [colors.pink] = 0x688071,      -- weathered spots
    [colors.orange] = 0xc53546,    -- red iris
}
local fallbackInk = {
    [colors.purple]=colors.brown, [colors.magenta]=colors.green,
    [colors.cyan]=colors.lime, [colors.pink]=colors.lightGray, [colors.orange]=colors.red,
}

-- Positions are cells in the courtyard. The camera and artwork use three
-- Pocket subpixels per cell, independently of the size of the terminal.
local W, H, CELL = game.width, game.height, 3
local dx, dy = {0, 1, 0, -1}, {-1, 0, 1, 0}

local function coords(index)
    return (index - 1) % W, math.floor((index - 1) / W)
end

local function plantApple(s)
    local occupied, near, free = {}, {}, {}
    for _, part in ipairs(s.body) do occupied[part] = true end
    local x, y = coords(s.body[1])
    for i = 1, W * H do
        if not occupied[i] then
            free[#free + 1] = i
            local ax, ay = coords(i)
            local distance = math.abs(ax - x) + math.abs(ay - y)
            if distance >= 4 and distance <= 9 then near[#near + 1] = i end
        end
    end
    if #free == 0 then s.phase, s.apple = "won", nil; return end
    local pool = #near > 0 and near or free
    s.apple = pool[math.random(#pool)]
end

local function reset(s)
    local middle = math.floor(H / 2) * W + math.floor(W / 2)
    s.body, s.direction, s.turns = {middle, middle-1, middle-2, middle-3, middle-4}, 2, {}
    s.score, s.phase = 0, "ready"
    s.travel, s.offset, s.oldTail = 1, CELL, nil
    s.cameraX, s.cameraY = nil, nil
    plantApple(s)
    return s
end

function game.new(customPalette)
    return reset({inkColumn=customPalette and 4 or 3})
end
game.keys = { [keys.up]=1, [keys.right]=2, [keys.down]=3, [keys.left]=4, [keys.space]="pause" }

function game.input(s, action)
    if action == "new" then reset(s)
    elseif action == "pause" then
        if s.phase == "playing" then s.phase = "paused"
        elseif s.phase == "paused" or s.phase == "ready" then s.phase = "playing" end
    elseif type(action) == "number" and (s.phase == "ready" or s.phase == "playing") then
        local last = s.turns[#s.turns] or s.direction
        if math.abs(action - last) == 2 then return nil, false end
        if action ~= last and #s.turns < 2 then s.turns[#s.turns + 1] = action end
        local starting = s.phase == "ready"
        s.phase = "playing"
        return nil, starting
    end
end

function game.swipe(dxCells, dyCells)
    -- Terminal characters are taller than they are wide.
    local x, y = dxCells*2, dyCells*3
    if math.max(math.abs(x), math.abs(y)) < 3 then return end
    if math.abs(x) > math.abs(y) then return x > 0 and 2 or 4 end
    return y > 0 and 3 or 1
end

function game.delay(s)
    if s.phase == "playing" then return 0.05 end
end

-- Commit one cell, retaining the tail's origin for interpolation. Each
-- following segment starts at the current position of its successor.
function game.step(s)
    if s.phase ~= "playing" then return end
    s.direction = table.remove(s.turns, 1) or s.direction
    local x, y = coords(s.body[1])
    x, y = x + dx[s.direction], y + dy[s.direction]
    if x < 0 or y < 0 or x >= W or y >= H then s.phase = "lost"; return end
    local nextHead = 1 + x + y * W
    local grow = nextHead == s.apple
    for i = 1, #s.body - (grow and 0 or 1) do
        if s.body[i] == nextHead then s.phase = "lost"; return end
    end
    s.oldTail = s.body[#s.body]
    if not grow then table.remove(s.body) end
    table.insert(s.body, 1, nextHead)
    if grow then s.score = s.score + 1; plantApple(s) end
end

function game.tick(s, elapsed)
    if s.phase ~= "playing" then return false end
    local oldOffset = s.offset
    local duration = math.max(0.15, 0.26 - s.score * 0.005)
    -- A stalled server may finish the current move but cannot run several
    -- unseen moves through the player's queued turns.
    local travel = s.travel + math.min(elapsed, 0.15) / duration
    local advanced = travel > 1
    if advanced then
        game.step(s)
        if s.phase ~= "playing" then s.offset, s.travel = CELL, 1; return true end
        travel = travel - 1
    end
    s.travel = travel
    s.offset = math.floor(travel * CELL + 0.5)
    return advanced or s.offset ~= oldOffset
end

-- One quiet repeating stone texture keeps the moving head and red apple
-- legible. An actual wall runs along the outside edge of the playable cells.
local floorRows = {}
for y = 0, H * CELL - 1 do
    local row = {}
    for x = 0, W * CELL - 1 do
        local colour = colors.black
        if x == 0 or y == 0 or x == W*CELL-1 or y == H*CELL-1 then
            colour = (x+y)%5 == 0 and colors.lightGray or colors.gray
        elseif (x + (math.floor(y / 9) % 2)*5) % 12 < (y % 9 == 0 and 3 or 1) and y % 9 < 2 then
            colour = colors.gray
        elseif (x + 3*y) % 41 == 0 and y % 7 == 0 then colour = colors.green end
        row[x] = colour
    end
    floorRows[y] = row
end

local function segmentPosition(s, index)
    local x, y = coords(s.body[index])
    if s.offset == CELL or not s.oldTail then return x*CELL, y*CELL end
    local ox, oy = coords(s.body[index+1] or s.oldTail)
    return ox*CELL + (x-ox)*s.offset, oy*CELL + (y-oy)*s.offset
end

local function track(previous, head, window, world)
    if window >= world then return -math.floor((window-world)/2) end
    local origin = previous or (head - math.floor(window/2))
    local inset = math.floor(window/3)
    origin = math.min(origin, head - inset)
    origin = math.max(origin, head - window + inset + 1)
    return math.max(0, math.min(origin, world-window))
end

-- Bake sparse stamps once. Coordinates and both colour variants are ready
-- for the animation loop, including the fallback for plain blit terminals.
local function bake(rows, sideRows)
    local size = #rows
    local inset = math.floor((CELL-size)/2)
    local art = {first=inset, last=inset+size-1, {}, {}, {}, {}}
    for direction = 1,4 do
        local sideView = sideRows and (direction == 2 or direction == 4)
        local pixels = sideView and sideRows or rows
        for y, row in ipairs(pixels) do
            assert(#row == size, "Expected square Naga artwork")
            for x = 1, size do
                local digit = tonumber(row:sub(x,x), 16)
                if digit then
                    local colour = 2^digit
                    local u,v = x-1,y-1
                    if sideView then
                        if direction == 4 then u = size-1-u end
                    elseif direction == 1 then u,v = size-1-u,size-1-v
                    elseif direction == 2 then u,v = v,size-1-u
                    elseif direction == 4 then u,v = size-1-v,u end
                    local stamp = art[direction]
                    stamp[#stamp+1] = {inset+u, inset+v, fallbackInk[colour] or colour, colour}
                end
            end
        end
    end
    return art
end

-- Original Pocket interpretation of the Twilight Forest 1.21.1 textures.
-- The front shows both eyes and the two long outer fangs. In profile the
-- eye stays above the jaw even when reversing the direction of the sprite.
local headArt = bake({
    " a2222222a ",
    "a292229229a",
    "a229669222a",
    "22aa222aa22",
    "20811211802",
    "20811211802",
    "a22fffff22a",
    "a00f00ff00a",
    "a00fffff00a",
    "aaf0ff0ffaa",
    " aa22222aa ",
}, {
    "  aa2222aa ",
    " a22992922a",
    "a229222662a",
    "a292222a222",
    "a2292288112",
    "aa222288112",
    "aa2222aa112",
    "a2aa2fffffa",
    " aa200f0f00",
    "  aa00fff00",
    "   aa222a0 ",
})
local plateArt = bake({
    " a222 ",
    "a9922a",
    "22966a",
    "22262a",
    "a222aa",
    " aaaa ",
})
local jointArt = bake({" a ","a2a"," a "})
local endArt = bake({"a22a","2992","a22a"," aaa"})
local appleArt = bake({"   c55", "   c55", " eeeee", "e00eee", "eeeeee", " ee e "})

local function sprite(box, x, y, art, direction, inkColumn)
    if x+art.last < 1 or y+art.last < 1 or x+art.first > box.width or y+art.first > box.height then return end
    for _, point in ipairs(art[direction or 3]) do
        local px,py = x+point[1],y+point[2]
        if px>=1 and py>=1 and px<=box.width and py<=box.height then
            box.canvas[py][px]=point[inkColumn]
        end
    end
end

local function drawBody(s, box, x0, y0)
    for i = #s.body, 2, -1 do
        local x,y = segmentPosition(s, i)
        local outgoing = s.body[i-1] - s.body[i]
        local behind = s.body[i+1] or s.oldTail
        local incoming = behind and s.body[i] - behind or outgoing
        local toward = outgoing
        if s.offset < CELL/2 and incoming ~= 0 then toward = incoming end
        local facing = toward == -W and 1 or toward == W and 3 or toward == -1 and 4 or 2
        local art = jointArt
        if i == #s.body then art = endArt
        elseif i%2 == 1 then art = plateArt end
        sprite(box, x+x0, y+y0, art, facing, s.inkColumn)
    end
end

local function paintWorld(s, box)
    local hx, hy = segmentPosition(s, 1)
    s.cameraX = track(s.cameraX, hx+1, box.width, W*CELL)
    s.cameraY = track(s.cameraY, hy+1, box.height, H*CELL)
    for y = 1, box.height do
        local dest = box.canvas[y]
        local source = floorRows[s.cameraY+y-1]
        for x = 1, box.width do
            dest[x] = source and source[s.cameraX+x-1] or colors.black
        end
    end
    local x0,y0 = 1-s.cameraX, 1-s.cameraY
    local bearing
    if s.apple then
        local ax,ay = coords(s.apple)
        local x,y = x0+ax*CELL, y0+ay*CELL
        sprite(box, x, y, appleArt, 3, s.inkColumn)
        if x+1 < 1 or x+1 > box.width or y+1 < 1 or y+1 > box.height then
            local horizontal = x < 1 and "<" or x+1 > box.width and ">" or ""
            local vertical = y < 1 and "^" or y+1 > box.height and "v" or ""
            bearing = horizontal .. vertical
        end
    end
    drawBody(s, box, x0, y0)
    sprite(box, hx+x0, hy+y0, headArt, s.direction, s.inkColumn)
    box:render()
    return bearing
end

local status = {ready="Swipe/Arrows", paused="Paused", lost="Lost", won="Won!"}
local buttons = {{4,"<"}, {1,"^"}, {3,"v"}, {2,">"}}

function game.draw(s, f)
    local box = arcade.canvas(f, 2, f.height-3)
    local bearing = paintWorld(s, box)
    arcade.zone(f, 1, 2, f.width, f.height-3, "swipe")
    arcade.button(f, 1, 1, 4, 1, "back", "Menu", colors.gray)
    local over = s.phase == "lost" or s.phase == "won"
    local label = over and "Retry" or s.phase == "playing" and "Pause" or "Play"
    local info = status[s.phase]
    if over then info = info .. " " .. s.score end
    if not info then
        local prefix = f.width < 25 and "A: " or "Apples "
        info = prefix .. s.score .. (bearing and " " .. bearing or "")
    end
    arcade.text(f, 6, 1, info, s.phase == "playing" and colors.lime or colors.yellow)
    arcade.button(f, f.width-4, 1, 5, 1, over and "new" or "pause", label, colors.blue)
    for i, button in ipairs(buttons) do
        local x = math.floor((i-1)*f.width/4)+1
        arcade.button(f, x, f.height-1, math.floor(i*f.width/4)-x+1, 2,
            button[1], button[2], i%2 == 0 and colors.green or colors.gray)
    end
end

return game
