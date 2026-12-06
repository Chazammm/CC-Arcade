local arcade = require("lib.arcade")
local game = {rightClick=true}
local SIDE, MINES = 8, 10
local grass = {"55555d","5dd55d","dcdcdc","cc1ccc","c1cc1c","cccccc"}
local stone = {"888888","888888","888888","888888","888887","777777"}
local flag = {"55ee5d","55eee5","d70ecc","c70ccc","c70c1c","c777cc"}
local tnt = {"1ee1ee","eeceec","eeceec","000000","eeeeee","eceece"}
local numberColors = {colors.blue, colors.green, colors.red, colors.purple,
    colors.brown, colors.cyan, colors.black, colors.gray}

local function reset(s)
    s.open, s.flags, s.count, s.flagsUsed = {}, {}, 0, 0
    s.mines, s.numbers, s.result, s.flagMode = nil, nil, nil, false
    return s
end

function game.new() return reset({}) end

local function neighbours(index, visit)
    local x, y = (index - 1) % SIDE, math.floor((index - 1) / SIDE)
    for row = math.max(0, y - 1), math.min(SIDE - 1, y + 1) do
        for col = math.max(0, x - 1), math.min(SIDE - 1, x + 1) do
            local other = row * SIDE + col + 1
            if other ~= index then visit(other) end
        end
    end
end

local function placeMines(s, first)
    local safe = {[first]=true}
    neighbours(first, function(i) safe[i] = true end)
    local pool = {}
    s.mines, s.numbers = {}, {}
    for i = 1, SIDE * SIDE do
        if not safe[i] then pool[#pool + 1] = i end
        s.numbers[i] = 0
    end
    for i = 1, MINES do
        local pick = math.random(i, #pool)
        pool[i], pool[pick] = pool[pick], pool[i]
        s.mines[pool[i]] = true
        neighbours(pool[i], function(n) s.numbers[n] = s.numbers[n] + 1 end)
    end
end

-- Reveal all the seeds in one flood. A chord with misplaced flags can
-- expose TNT, just like digging the mined cell directly.
local function reveal(s, seeds)
    local queue = {}
    local function enqueue(i)
        if not s.flags[i] and not s.open[i] then
            if s.mines[i] then s.result = "Hit TNT"; return end
            s.open[i] = true
            queue[#queue+1] = i
        end
    end
    for _, i in ipairs(seeds) do enqueue(i) end
    local at = 1
    while at <= #queue do
        local index = queue[at]
        at, s.count = at+1, s.count+1
        if s.numbers[index] == 0 then neighbours(index, enqueue) end
    end
    if not s.result and s.count == SIDE*SIDE-MINES then s.result = "Field cleared!" end
end

function game.input(s, action, right)
    if action == "new" then
        reset(s)
    elseif action == "mode" and not s.result then
        s.flagMode = not s.flagMode
    elseif type(action) == "number" and not s.result then
        if s.open[action] then
            local number = s.numbers[action]
            if right or s.flagMode or number == 0 then return nil, false end
            local marked, hidden = 0, {}
            neighbours(action, function(i)
                if s.flags[i] then marked = marked+1
                elseif not s.open[i] then hidden[#hidden+1] = i end
            end)
            if marked ~= number or #hidden == 0 then return nil, false end
            reveal(s, hidden)
        elseif right or s.flagMode then
            if s.flags[action] then
                s.flags[action], s.flagsUsed = nil, s.flagsUsed-1
            elseif s.flagsUsed < MINES then
                s.flags[action], s.flagsUsed = true, s.flagsUsed+1
            end
        elseif not s.flags[action] then
            if not s.mines then placeMines(s, action) end
            reveal(s, {action})
        end
    end
end

function game.draw(s, frame)
    arcade.button(frame, 1, 1, 5, 1, "back", "Menu", colors.gray)
    arcade.text(frame, 7, 1, s.result or ("TNT flags " .. s.flagsUsed .. "/" .. MINES), colors.yellow)
    local grid = arcade.grid(frame, SIDE, SIDE)
    for index = 1, SIDE * SIDE do
        local x = grid.x + (index - 1) % SIDE * grid.cw
        local y = grid.y + math.floor((index - 1) / SIDE) * grid.ch
        local sprite = grass
        if s.result and s.mines[index] then sprite = tnt
        elseif s.flags[index] then sprite = flag
        elseif s.open[index] then sprite = stone end
        arcade.tile(frame, x, y, grid.cw, grid.ch, sprite)
        if sprite == tnt and grid.cw >= 3 then
            -- Three real terminal glyphs stay crisp even at Pocket scale.
            arcade.text(frame, x, y+grid.ch-1, "TNT", colors.black, colors.white)
        end
        local n = s.open[index] and s.numbers[index]
        if n and n > 0 then
            arcade.text(frame, x + math.floor(grid.cw / 2), y, tostring(n), numberColors[n], colors.lightGray)
        end
        arcade.zone(frame, x, y, grid.cw, grid.ch, index)
    end
    local mid = math.floor(frame.width / 2)
    arcade.button(frame, 1, frame.height - 1, mid, 2, "mode", s.flagMode and "Flag mode" or "Dig mode",
        s.flagMode and colors.red or colors.green)
    arcade.button(frame, mid + 1, frame.height - 1, frame.width - mid, 2, "new", "New field", colors.blue)
end

return game
