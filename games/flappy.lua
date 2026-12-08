local arcade = require("lib.arcade")
local game = {}

-- Flappy Chicken: a Minecraft chicken flutters between pillars of stone
-- bricks and oak logs. Everything moves in single Pocket pixels at twenty
-- frames a second, the fastest a CC timer fires, so the scroll is as smooth
-- as the Pocket can show it. Pillar ends sit on glyph rows and every sprite
-- keeps two inks per 2x3 glyph, so moving art never smears.
game.palette = {
    [colors.white]     = 0xfdfdfd, -- chicken feathers
    [colors.orange]    = 0xf0a22c, -- beak and legs
    [colors.red]       = 0xc9261d, -- wattle
    [colors.lightBlue] = 0x86bff2, -- sky
    [colors.cyan]      = 0xdcecf9, -- clouds
    [colors.lightGray] = 0x9d9d9d, -- stone bricks, wing crease
    [colors.gray]      = 0x5d5d5d, -- mortar
    [colors.brown]     = 0x6b5131, -- oak bark
    [colors.purple]    = 0x3e2d18, -- oak bark grooves
    [colors.green]     = 0x3c8527, -- leaves, moss
    [colors.lime]      = 0x79bc3a, -- grass, light leaves
    [colors.pink]      = 0x8b5b34, -- dirt
    [colors.magenta]   = 0x5c3a1e, -- dark dirt
    [colors.yellow]    = 0xffd83d, -- score
}
-- Terminals without a custom palette get the nearest standard colours.
local fallbackInk = {
    [colors.pink]=colors.brown, [colors.magenta]=colors.brown, [colors.purple]=colors.gray,
}

local BEST_FILE = "/.flappy_best"
local STEP = 0.05                 -- seconds per physics step (one game tick)
local GRAVITY, FLAP, MAX_FALL = 0.3, -2.2, 3.2  -- pixels per step
local GROUND, SPACING = 6, 30     -- ground height, pixels between pillars
game.STEP, game.SPACING = STEP, SPACING

-- Sprites are blit digits, "." is transparent. Within any two-pixel column
-- pair, every three consecutive rows hold at most two inks, sky included,
-- so the chicken stays crisp at every height.
local chicken = {
    glide = {"....00..", "....00..", "00000f..", "00000011", "08880011", "000000ee", "000000ee", "..11....", "..11...."},
    up    = {"..0.00..", ".00000..", "00000f..", "00000011", "00000011", "000000ee", "000000ee", "..11....", "..11...."},
    down  = {"....00..", "....00..", "00000f..", "00000011", "00000011", "000000ee", "000000ee", "00110...", "..11...."},
}
-- Pillar textures repeat every six rows: two glyph bands, at most two
-- inks per band and one ink down each edge, so a pillar can slide by one
-- pixel without its edge glyphs ever needing a third colour.
local pillars = {
    stone = {
        shaft = {"78887887", "78887887", "77777777", "78788887", "78788887", "77777777"},
        cap   = {"dddddddddd", "d8dd88d8dd", "d88888888d", "7888788887", "7888788887", "7777777777"},
    },
    log = {
        shaft = {"acacccca", "acaccaca", "acccacca", "accacaca", "acaccaca", "accaccca"},
        cap   = {"dd5ddd5ddd", "d5dd5dd5dd", "ddd5ddd55d", "d5ddd5dd5d", "dd5d5ddd5d", "ddddd5dddd"},
    },
}
local groundArt = {"55555555", "55655565", "66666666", "66266662", "62666266", "66626666"}
local clouds = {
    {x=4, band=2, rows={"..9999..", "99999999", "........"}},
    {x=40, band=6, rows={"...99...", ".999999.", "........"}},
    {x=62, band=1, rows={"........", "...999..", "9999999."}},
}
game.chicken, game.pillars, game.groundArt, game.clouds = chicken, pillars, groundArt, clouds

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

local function reset(s, CW, CH)
    s.CW, s.CH = CW or s.CW, CH or s.CH
    s.air = s.CH - GROUND
    s.bands = math.floor(s.air / 3)
    -- The chicken's left edge starts a glyph, so its columns pair up exactly.
    s.cx = math.floor(s.CW * 0.28 / 2) * 2 + 1
    s.home = math.floor(s.air / 2) - 5
    s.y, s.vy, s.wing = s.home, 0, 0
    s.pillars, s.dist, s.clock, s.timer = {}, 0, 0, 0
    s.score, s.phase, s.newBest, s.lastTop = 0, "ready", false, nil
    return s
end

function game.new(customPalette)
    return reset({customPalette=customPalette, best=loadBest()}, 52, 57)
end

game.keys = {
    [keys.space]="flap", [keys.up]="flap", [keys.w or -1]="flap",
    [keys.enter or -2]="pause", [keys.p or -3]="pause",
}

-- Gaps shrink from nine glyph rows to seven as the score climbs. The
-- chicken is nine pixels tall and one flap lifts it about seven and a half.
function game.gapBands(s)
    local gap = s.score < 10 and 9 or s.score < 30 and 8 or 7
    return math.max(5, math.min(gap, s.bands - 4))
end

local function spawn(s, x)
    local gap = game.gapBands(s)
    local lo, hi = 2, s.bands - 2 - gap
    local prev = s.lastTop or math.floor((lo + hi) / 2)
    -- Neighbouring gaps never move further than two flaps can follow.
    local top = math.random(math.max(lo, math.min(hi, prev - 3)), math.max(lo, math.min(hi, prev + 3)))
    s.lastTop = top
    s.pillars[#s.pillars + 1] = {x=x, top=top, gap=gap,
        kind=math.random(2) == 1 and "stone" or "log"}
end

local function flap(s)
    s.vy, s.wing = FLAP, 6
    sound("entity.ender_dragon.flap", 0.35, 1.9 + math.random() * 0.2)
end

local function finish(s)
    s.phase = "over"
    if s.score > s.best then
        s.best, s.newBest = s.score, true
        saveBest(s.best)
        sound("entity.player.levelup", 1, 1.2)
    end
end

local function crash(s, grounded)
    s.phase, s.timer = "dying", 16
    s.vy = grounded and 0 or math.min(s.vy, -1.2)
    sound("entity.chicken.hurt", 1, 1)
end

local function pose(s)
    if s.phase == "dying" or s.phase == "over" then return chicken.glide end
    if s.wing > 3 then return chicken.down end
    if s.wing > 0 or s.vy > 1.6 then return chicken.up end
    return chicken.glide
end

-- Pixel-exact collision with what is on screen, forgiving only the tail
-- and beak tips. Those columns pair up with a solid neighbour, so a tip over
-- a pillar edge never puts three inks in a glyph. Shafts are eight pixels
-- wide; the caps at the gap stick out one pixel on each side.
function game.hits(s)
    local y0 = math.floor(s.y + 0.5)
    local sprite = pose(s)
    for _, p in ipairs(s.pillars) do
        if s.cx + 6 >= p.x - 1 and s.cx + 1 <= p.x + 8 then
            local gapTop, gapBottom = 3 * p.top, 3 * (p.top + p.gap)
            for r = 1, #sprite do
                local py, row = y0 + r - 1, sprite[r]
                local cap = py <= gapTop and py > gapTop - 6 or py > gapBottom and py <= gapBottom + 6
                if py <= gapTop or py > gapBottom then
                    for i = 2, 7 do
                        local px = s.cx + i - 1
                        if row:sub(i, i) ~= "." and px >= p.x - (cap and 1 or 0) and px <= p.x + (cap and 8 or 7) then
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

local function scroll(s)
    s.dist = s.dist + 1
    for i = #s.pillars, 1, -1 do
        local p = s.pillars[i]
        p.x = p.x - 1
        if p.x + 9 < 1 then table.remove(s.pillars, i) end
    end
end

function game.step(s)
    s.clock = s.clock + 1
    if s.wing > 0 then s.wing = s.wing - 1 end
    if s.phase == "ready" then
        scroll(s)
        s.y = s.home + math.sin(s.clock / 4) * 1.5
        if s.clock % 12 == 0 then s.wing = 6 end
    elseif s.phase == "playing" then
        s.vy = math.min(MAX_FALL, s.vy + GRAVITY)
        s.y = s.y + s.vy
        if s.y < -6 then s.y, s.vy = -6, 0 end
        scroll(s)
        local last = s.pillars[#s.pillars]
        if not last then spawn(s, s.CW + 16)
        elseif last.x <= s.CW + 1 - SPACING then spawn(s, last.x + SPACING) end
        for _, p in ipairs(s.pillars) do
            if not p.passed and p.x + 8 <= s.cx then
                p.passed, s.score = true, s.score + 1
                if s.score % 10 == 0 then sound("entity.chicken.egg", 1, 1.2)
                else sound("entity.experience_orb.pickup", 0.6, 1.1 + math.min(s.score, 40) * 0.01) end
            end
        end
        if s.y + 8 >= s.air then s.y = s.air - 8; crash(s, true)
        elseif game.hits(s) then crash(s) end
    elseif s.phase == "dying" then
        if s.y < s.air - 8 then
            s.vy = math.min(MAX_FALL, s.vy + GRAVITY)
            s.y = math.min(s.air - 8, s.y + s.vy)
            if s.y >= s.air - 8 then sound("entity.chicken.death", 0.8, 1) end
        else
            s.timer = s.timer - 1
            if s.timer <= 0 then finish(s) end
        end
    end
end

-- One timer event can stand for more than one step when the server lags:
-- catch up by whole steps so the game keeps its speed.
function game.tick(s, dt)
    local n = math.max(1, math.min(3, math.floor((dt or STEP) / STEP + 0.5)))
    for _ = 1, n do
        game.step(s)
        if s.phase ~= "playing" and s.phase ~= "dying" and s.phase ~= "ready" then break end
    end
    return true
end

function game.delay(s)
    if s.phase == "ready" or s.phase == "playing" or s.phase == "dying" then return STEP end
end

function game.input(s, action)
    if action == "new" then reset(s); return end
    if action == "pause" then
        if s.phase == "playing" then s.phase = "paused"
        elseif s.phase == "paused" then s.phase = "playing"
        elseif s.phase == "ready" then s.phase = "playing"; flap(s)
        elseif s.phase == "over" then reset(s) end
    elseif action == "flap" then
        if s.phase == "ready" or s.phase == "paused" then s.phase = "playing"; flap(s)
        elseif s.phase == "playing" then flap(s); return nil, false
        elseif s.phase == "over" then reset(s)
        else return nil, false end
    end
end

-- Drawing ------------------------------------------------------------------

local inks = {}
for i = 0, 15 do inks[("%x"):format(i)] = 2 ^ i end

local function ink(s, colour)
    if s.customPalette then return colour end
    return fallbackInk[colour] or colour
end

-- Textures are decoded into colour numbers once per palette mode.
local decoded = {[true]=setmetatable({}, {__mode="k"}), [false]=setmetatable({}, {__mode="k"})}
local function texel(s, rows, row, col)
    local custom = s.customPalette and true or false
    local grid = decoded[custom][rows]
    if not grid then
        grid = {}
        for y, line in ipairs(rows) do
            grid[y] = {}
            for x = 1, #line do grid[y][x] = ink(s, inks[line:sub(x, x)]) end
        end
        decoded[custom][rows] = grid
    end
    return grid[row][col]
end

local function drawPillar(s, canvas, p)
    local tex = pillars[p.kind]
    local gapTop, gapBottom = 3 * p.top, 3 * (p.top + p.gap)
    for px = math.max(1, p.x - 1), math.min(s.CW, p.x + 8) do
        local capCol, shaftCol = px - p.x + 2, px - p.x + 1
        local shaft = shaftCol >= 1 and shaftCol <= 8
        for py = 1, s.air do
            local colour
            if py <= gapTop then
                if py > gapTop - 6 then colour = texel(s, tex.cap, gapTop - py + 1, capCol)
                elseif shaft then colour = texel(s, tex.shaft, (py - 1) % 6 + 1, shaftCol) end
            elseif py > gapBottom then
                if py <= gapBottom + 6 then colour = texel(s, tex.cap, py - gapBottom, capCol)
                elseif shaft then colour = texel(s, tex.shaft, (py - 1) % 6 + 1, shaftCol) end
            end
            if colour then canvas[py][px] = colour end
        end
    end
end

-- Sky and clouds are background: where a glyph ends up with three inks,
-- background pixels give way so the foreground keeps its shape.
local function settle(s, box)
    local sky, cloud = ink(s, colors.lightBlue), ink(s, colors.cyan)
    local canvas = box.canvas
    for gy = 1, box.height - 2, 3 do
        local l1, l2, l3 = canvas[gy], canvas[gy + 1], canvas[gy + 2]
        for gx = 1, box.width - 1, 2 do
            -- Count background pixels and up to three foreground inks.
            local skyN, cloudN, h1, n1, h2, n2, more = 0, 0, nil, 0, nil, 0, false
            for i = 0, 5 do
                local line = i < 2 and l1 or i < 4 and l2 or l3
                local c = line[gx + i % 2]
                if c == sky then skyN = skyN + 1
                elseif c == cloud then cloudN = cloudN + 1
                elseif c == h1 or not h1 then h1, n1 = c, n1 + 1
                elseif c == h2 or not h2 then h2, n2 = c, n2 + 1
                else more = true end
            end
            local hardN = (h1 and 1 or 0) + (h2 and 1 or 0)
            local softInks = (skyN > 0 and 1 or 0) + (cloudN > 0 and 1 or 0)
            if not more and softInks > 0 and hardN + softInks > 2 then
                -- One foreground ink keeps the commoner background ink;
                -- two foreground inks take the background pixels over.
                local into = n2 > n1 and h2 or h1
                if hardN <= 1 then into = skyN >= cloudN and sky or cloud end
                for i = 0, 5 do
                    local line = i < 2 and l1 or i < 4 and l2 or l3
                    local x = gx + i % 2
                    local c = line[x]
                    if (c == sky or c == cloud) and c ~= into then line[x] = into end
                end
            end
        end
    end
end

local function paint(s, box)
    local canvas = box.canvas
    local sky = ink(s, colors.lightBlue)
    for py = 1, box.height do
        local line = canvas[py]
        for px = 1, box.width do line[px] = sky end
    end
    -- Clouds drift at a third of the pillars' speed.
    if s.customPalette then
        local period = math.max(s.CW + 24, 80)
        for _, c in ipairs(clouds) do
            local x0 = (c.x - math.floor(s.dist / 3)) % period - 12
            for r, row in ipairs(c.rows) do
                local py = c.band * 3 + r
                for i = 1, #row do
                    local px = x0 + i
                    if row:sub(i, i) ~= "." and px >= 1 and px <= s.CW and py <= s.air then
                        canvas[py][px] = ink(s, colors.cyan)
                    end
                end
            end
        end
    end
    for _, p in ipairs(s.pillars) do drawPillar(s, canvas, p) end
    for py = s.air + 1, s.CH do
        local row, line = py - s.air, canvas[py]
        for px = 1, s.CW do line[px] = texel(s, groundArt, row, (px - 1 + s.dist) % 8 + 1) end
    end
    local sprite = pose(s)
    local flipped = s.phase == "dying" or s.phase == "over"
    local y0 = math.floor(s.y + 0.5)
    for r = 1, #sprite do
        local row = sprite[flipped and #sprite + 1 - r or r]
        local py = y0 + r - 1
        if py >= 1 and py <= s.CH then
            local line = canvas[py]
            for i = 1, #row do
                local d = row:sub(i, i)
                local px = s.cx + i - 1
                if d ~= "." and px <= s.CW then line[px] = ink(s, inks[d]) end
            end
        end
    end
    settle(s, box)
end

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
    local rows = f.height - 1
    if s.CW ~= f.width * 2 or s.CH ~= rows * 3 then reset(s, f.width * 2, rows * 3) end
    local box = arcade.canvas(f, 2, rows)
    paint(s, box)
    box:render()
    local middle = 1 + math.floor(rows / 2)
    if s.phase == "ready" then
        banner(f, 3, "Flappy Chicken", colors.white, colors.red)
        banner(f, f.height - 3, "Tap to flap", colors.yellow, colors.gray)
        if s.best > 0 then banner(f, f.height - 2, "Best " .. s.best, colors.lightGray, colors.gray) end
    elseif s.phase == "paused" then
        banner(f, middle, "Paused", colors.yellow, colors.gray)
    elseif s.phase == "over" then
        banner(f, middle - 2, "Game over", colors.white, colors.red)
        banner(f, middle - 1, (s.newBest and "New best " or "Score ") .. s.score, colors.yellow, colors.gray)
        if not s.newBest then banner(f, middle, "Best " .. s.best, colors.lightGray, colors.gray) end
        banner(f, middle + 2, "Tap to retry", colors.white, colors.gray)
    end
    arcade.zone(f, 1, 2, f.width, rows, "flap")
    arcade.button(f, 1, 1, 4, 1, "back", "Menu", colors.gray)
    local score = tostring(s.score)
    arcade.text(f, math.floor((f.width - #score) / 2) + 1, 1, score,
        s.phase == "playing" and colors.yellow or colors.white)
    local over = s.phase == "over"
    local label = over and "New" or s.phase == "playing" and "II" or "Go"
    local right = f.width - #label - 1
    local best = "B" .. s.best
    if right - #best > math.floor((f.width + #score) / 2) + 1 then
        arcade.text(f, right - #best, 1, best, colors.lightGray)
    end
    arcade.button(f, right + 1, 1, #label + 1, 1, over and "new" or "pause", label, colors.blue)
end

return game
