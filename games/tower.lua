local arcade = require("lib.arcade")
local game = {}

-- Barrel Tower: Steve climbs an iron scaffold to reach Alex while a Mutant
-- Zombie hurls oak barrels and TNT down the girders. One level cell is one
-- terminal character, two by three Pocket pixels, and every cell of every
-- sprite holds at most two inks, so the art renders exactly on the Pocket.
game.palette = {
    [colors.orange]    = 0xe0752c, -- Alex's hair
    [colors.magenta]   = 0xc6926e, -- skin
    [colors.lightBlue] = 0x4fe0d8, -- diamond sword
    [colors.yellow]    = 0xffd83d, -- magma eyes, score
    [colors.lime]      = 0x63a83c, -- Alex's shirt
    [colors.pink]      = 0x2b4325, -- Mutant Zombie shadow
    [colors.gray]      = 0x5a5a5a, -- iron, dark
    [colors.lightGray] = 0xc8c8c8, -- iron, light
    [colors.cyan]      = 0x14a0a6, -- Steve's shirt
    [colors.purple]    = 0x4a2f16, -- dark oak, hair
    [colors.blue]      = 0x3a3a9c, -- Steve's trousers
    [colors.brown]     = 0x9a6f3a, -- oak
    [colors.green]     = 0x5f8a4e, -- Mutant Zombie skin
    [colors.red]       = 0xd0281e, -- TNT, magma
}
-- Terminals without a custom palette get the nearest standard colours.
local fallbackInk = {
    [colors.magenta]=colors.pink, [colors.pink]=colors.gray, [colors.purple]=colors.brown,
}

local BEST_FILE = "/.tower_best"
local W, H = 26, 17

-- Stages are drawn as text: "=" iron girder, "H" ladder, "h" broken ladder
-- that only barrels can use. Two characters make one ladder. Both stages are
-- original layouts for this game.
local stages = {
    {
        name = "Iron Ramps",
        map = {
            "..........................",
            "..........................",
            ".......========...........",
            "..........HH..............",
            "..........HH..............",
            "..........HH.=============",
            "..===========.hh...hh.....",
            "...HH.........hh...hh.....",
            "...HH.........hh...hh.....",
            "...HH.........hh...hh.....",
            "============..hh...hh.....",
            ".........hh.============..",
            ".........hh.........HH....",
            ".........hh.........HH....",
            ".........hh.........HH....",
            ".........hh..=============",
            "=============.............",
        },
        goal = 3, alex = {8, 3}, zombie = {22, 6}, start = {3, 17},
        cauldron = {1, 17}, swords = {{1, 9}, {17, 4}},
    },
    {
        name = "Broken Bridges",
        map = {
            "..........................",
            "..........................",
            "========..................",
            "......HH..................",
            "..========================",
            "..hh.....hh.......HH......",
            "..hh.....hh.......HH......",
            "..hh.....hh.......HH......",
            "================..========",
            ".HH.........hh......hh....",
            ".HH.........hh......hh....",
            ".HH.........hh......hh....",
            "=======..=================",
            "...hh.........hh......HH..",
            "...hh.........hh......HH..",
            "...hh.........hh......HH..",
            "==========================",
        },
        goal = 3, alex = {2, 3}, zombie = {22, 5}, start = {4, 17},
        cauldron = {1, 17}, swords = {{25, 15}, {25, 11}},
    },
}
game.stages = stages

-- Sprites list pixel rows in blit digits; "f" is the black night sky.
local art = {
    steve   = {"aaaa", "a2a2", "2222", "9999", "9bb9", "bbbb"},
    climbA  = {"aaaa", "aaaa", "a22a", "9999", "9bb9", "bbbb"},
    climbB  = {"aaaa", "aaaa", "a22a", "9999", "bbbb", "bbbb"},
    alex    = {"1111", "1222", "1122", "5555", "5cc5", "cccc"},
    zombie  = {"ffddddff", "fdfdfddf", "dddddddd", "dd0000dd", "dddddddd", "dfddddfd",
               "df6666fd", "df6666fd", "df6666fd", "dd6666dd", "dd6ff6dd", "ff6ff6ff"},
    roaring = {"dfddddfd", "dffdfdfd", "dddddddd", "dd0000dd", "ffddddff", "ffddddff",
               "ff6666ff", "ff6666ff", "ff6666ff", "ff6666ff", "ff6ff6ff", "ff6ff6ff"},
    barrelA = {"acca", "cccc", "acca"},
    barrelB = {"caac", "cccc", "caac"},
    tntA    = {"eeee", "0000", "eeee"},
    tntB    = {"e0ee", "e0ee", "e0ee"},
    magmaA  = {"eeee", "e44e", "eeee"},
    magmaB  = {"e44e", "eeee", "eeee"},
    sword   = {"fff3", "ff3f", "aaff"},
    bladeUp = {"f3", "f3", "f3"},
    bladeFw = {"ff", "33", "ff"},
    cauldA  = {"7117", "7777", "7777"},
    cauldB  = {"7447", "7777", "7777"},
    heart   = {"feefee", "feeeee", "ffeeef"},
    spark   = {"f4f4", "4f4f", "f4f4"},
    girderA = {"88", "77", "77"},
    girderB = {"88", "78", "77"},
    ladderL = {"cf", "cc", "cf"},
    ladderR = {"fc", "cc", "fc"},
}
local function mirror(rows)
    local out = {}
    for i, row in ipairs(rows) do out[i] = row:reverse() end
    return out
end
local left = {}
for _, name in ipairs({"steve", "bladeFw"}) do left[name] = mirror(art[name]) end
game.art = art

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

-- Level geometry ------------------------------------------------------------

local function cellAt(s, x, y)
    local row = s.map[y]
    if not row or x < 1 or x > W then return "." end
    return row:sub(x, x)
end

local function solid(s, x, y)
    if y > H then return true end
    return cellAt(s, x, y) == "="
end

-- Two-wide bodies rest on a girder below either column.
local function supported(s, x, feet)
    return solid(s, x, feet) or solid(s, x + 1, feet)
end

local function blocked(s, x, top, bottom)
    if x < 1 or x + 1 > W then return true end
    for y = top, bottom do
        if solid(s, x, y) or solid(s, x + 1, y) then return true end
    end
    return false
end

-- Each vertical run of ladder characters joins the girder above it to the
-- girder below it.
local function findLadders(map)
    local ladders = {}
    for x = 1, W - 1 do
        for y = 1, H do
            local c = map[y]:sub(x, x)
            local above = y > 1 and map[y - 1]:sub(x, x) or "."
            local before = x > 1 and map[y]:sub(x - 1, x - 1) or "."
            if (c == "H" or c == "h") and above ~= c and before ~= c then
                local last = y
                while last < H and map[last + 1]:sub(x, x) == c do last = last + 1 end
                ladders[#ladders + 1] = {x=x, top=y - 1, bottom=last + 1, broken=c == "h"}
            end
        end
    end
    return ladders
end
game.findLadders = findLadders

-- Touch play is forgiving: a ladder up to two columns away can be grabbed.
local function ladderAt(s, x, feet, endName)
    local best
    for _, ladder in ipairs(s.ladders) do
        if ladder[endName] == feet and not ladder.broken and math.abs(ladder.x - x) <= 2
                and (not best or math.abs(ladder.x - x) < math.abs(best.x - x)) then
            best = ladder
        end
    end
    return best
end

-- Round state --------------------------------------------------------------

local function difficulty(s)
    return s.loop * 2 + s.stageIndex - 2
end

local function loadStage(s)
    local stage = stages[s.stageIndex]
    s.stage, s.map, s.ladders = stage, stage.map, findLadders(stage.map)
    s.steve = {x=stage.start[1], feet=stage.start[2], dir=1, walk=0, climb=0, jump=0, fall=0}
    s.barrels, s.cubes, s.effects = {}, {}, {}
    s.swords = {}
    for i, sword in ipairs(stage.swords) do s.swords[i] = {x=sword[1], y=sword[2]} end
    s.bonus = math.min(8000, 5000 + 1000 * (s.loop - 1))
    s.clock, s.throwTimer, s.throwGap, s.thrown, s.timer = 0, 40, 40, 0, 0
    s.heldBarrel, s.roar = false, false
end

local function reset(s)
    s.score, s.lives, s.loop, s.stageIndex = 0, 3, 1, 1
    s.phase, s.newBest, s.extraLife = "ready", false, false
    s.held = {}
    loadStage(s)
    return s
end

-- Jump straight to a stage, for previews and tests.
function game.startStage(s, index, loop)
    s.stageIndex, s.loop = index, loop or s.loop
    loadStage(s)
end

function game.new(customPalette)
    return reset({customPalette=customPalette, best=loadBest()})
end

local function addScore(s, points)
    s.score = s.score + points
    if not s.extraLife and s.score >= 10000 then
        s.extraLife, s.lives = true, s.lives + 1
        sound("entity.player.levelup", 1, 1.5)
    end
end

local function die(s, cause)
    if s.phase ~= "playing" then return end
    s.phase, s.timer, s.cause = "dying", 30, cause
    sound("entity.player.hurt", 1, 0.8)
end

-- Input --------------------------------------------------------------------

game.keys = {
    [keys.left]="holdLeft", [keys.right]="holdRight", [keys.up]="holdUp", [keys.down]="holdDown",
    [keys.a or -1]="holdLeft", [keys.d or -2]="holdRight", [keys.w or -3]="holdUp", [keys.s or -4]="holdDown",
    [keys.space]="jump", [keys.enter or -5]="pause", [keys.p or -6]="pause",
}
game.keysUp = {
    [keys.left]="releaseLeft", [keys.right]="releaseRight", [keys.up]="releaseUp", [keys.down]="releaseDown",
    [keys.a or -1]="releaseLeft", [keys.d or -2]="releaseRight", [keys.w or -3]="releaseUp", [keys.s or -4]="releaseDown",
}

local function startClimb(s, direction)
    local p = s.steve
    if p.onLadder then p.climb = direction; return true end
    if p.jump > 0 or p.fall > 0 or not supported(s, p.x, p.feet) then return false end
    local ladder = ladderAt(s, p.x, p.feet, direction < 0 and "bottom" or "top")
    if not ladder then return false end
    p.onLadder, p.climb, p.walk = ladder, direction, 0
    return true
end

local function jump(s)
    local p = s.steve
    if p.onLadder or p.jump > 0 or p.fall > 0 or not supported(s, p.x, p.feet) then return end
    if blocked(s, p.x, p.feet - 3, p.feet - 3) then return end
    p.feet, p.jump, p.jumpDir, p.jumpId = p.feet - 1, 12, p.walk, (p.jumpId or 0) + 1
    sound("entity.rabbit.jump", 0.8, 1)
end

local moves = {left=-1, right=1, holdLeft=-1, holdRight=1}
local climbs = {up=-1, down=1, holdUp=-1, holdDown=1}
local releases = {releaseLeft={"x", -1}, releaseRight={"x", 1}, releaseUp={"y", -1}, releaseDown={"y", 1},
    releaseX={"x"}, releaseY={"y"}}
local heldKey = {holdLeft="x-1", holdRight="x1", holdUp="y-1", holdDown="y1"}

local function forget(s, axis, direction)
    if direction then s.held[axis .. direction] = nil
    else s.held[axis .. "-1"], s.held[axis .. "1"] = nil, nil end
end

-- Releasing one key while the opposite one is still held turns around
-- instead of stopping, so quick left-right changes on a keyboard work.

local function release(s, axis, direction)
    local p = s.steve
    local field = axis == "x" and "walk" or "climb"
    forget(s, axis, direction)
    if direction and p[field] ~= direction then return end
    local other = direction and -direction
    if other and s.held[axis .. other] and (axis == "x" and not p.onLadder or axis == "y" and p.onLadder) then
        p[field] = other
        if axis == "x" then p.dir = other end
    else
        p[field] = 0
    end
end

-- Holding a touch button walks or climbs until it is let go; a short tap
-- keeps the move going until the next tap.
function game.release(s, action, held)
    if held < 0.3 then return end
    if action == "left" or action == "right" then return "release" .. (action == "left" and "Left" or "Right") end
    if action == "up" or action == "down" then return "release" .. (action == "up" and "Up" or "Down") end
end

function game.input(s, action)
    if action == "new" then reset(s); return end
    if action == "pause" then
        if s.phase == "playing" then s.phase = "paused"
        elseif s.phase == "paused" or s.phase == "ready" then s.phase = "playing"
        elseif s.phase == "over" then reset(s) end
        return
    end
    if heldKey[action] then s.held[heldKey[action]] = true end
    if s.phase == "over" then return nil, false end
    if releases[action] and s.phase ~= "playing" then
        forget(s, releases[action][1], releases[action][2])
        return nil, false
    end
    if s.phase == "ready" or s.phase == "paused" then s.phase = "playing" end
    if s.phase ~= "playing" then return nil, false end
    local p = s.steve
    if moves[action] then
        local direction = moves[action]
        if p.onLadder then return end
        -- Touch buttons latch: tap again to stop. Held keys walk until released.
        if p.walk == direction and not action:find("hold") then p.walk = 0
        else p.walk, p.dir = direction, direction end
    elseif climbs[action] then
        local direction = climbs[action]
        if p.onLadder and p.climb == direction and not action:find("hold") then p.climb = 0
        elseif not startClimb(s, direction) and not action:find("hold") then p.walk = 0 end
    elseif action == "jump" then jump(s)
    elseif releases[action] then release(s, releases[action][1], releases[action][2])
    end
end

-- Simulation, one step every 50 ms -------------------------------------------

local function overlaps(ax, atop, abottom, bx, btop, bbottom)
    return ax <= bx + 1 and bx <= ax + 1 and atop <= bbottom and btop <= abottom
end

local function moveSteve(s)
    local p = s.steve
    if p.sword then
        p.sword = p.sword - 1
        if p.sword <= 0 then p.sword = nil end
    end
    if p.onLadder and p.climb == 0 and p.x == p.onLadder.x
            and (p.feet == p.onLadder.bottom or p.feet == p.onLadder.top) then
        p.onLadder = nil -- Let go at either end of the ladder.
    end
    if p.onLadder then
        -- Step sideways onto a nearby ladder at walking pace before climbing.
        if p.x ~= p.onLadder.x then
            if s.clock % 2 == 0 then
                p.dir = p.onLadder.x > p.x and 1 or -1
                p.x, p.frame = p.x + p.dir, not p.frame
            end
            return
        end
        if p.climb ~= 0 and s.clock % 3 == 0 then
            p.feet = p.feet + p.climb
            p.frame = not p.frame
            local ladder = p.onLadder
            if p.feet <= ladder.top or p.feet >= ladder.bottom then
                p.feet = math.max(ladder.top, math.min(ladder.bottom, p.feet))
                p.onLadder, p.climb = nil, 0
            end
        end
        return
    end
    if p.jump > 0 then
        p.jump = p.jump - 1
        if p.jumpDir ~= 0 and p.jump % 2 == 0 and not blocked(s, p.x + p.jumpDir, p.feet - 2, p.feet - 1) then
            p.x = p.x + p.jumpDir
        end
        return
    end
    if not supported(s, p.x, p.feet) then
        p.feet, p.fall = p.feet + 1, p.fall + 1
        if supported(s, p.x, p.feet) then
            local fell = p.fall
            p.fall = 0
            if fell >= 3 then die(s, "Fell too far") end
        end
        return
    end
    p.fall = 0
    if p.walk ~= 0 and s.clock % 2 == 0 then
        local nx = p.x + p.walk
        p.dir = p.walk
        if nx < 1 or nx + 1 > W then p.walk = 0; return end
        local feet = p.feet
        -- Climb one girder step, never a wall.
        if blocked(s, nx, feet - 2, feet - 1) then
            if blocked(s, nx, feet - 3, feet - 2) then p.walk = 0; return end
            feet = feet - 1
        end
        p.x, p.feet = nx, feet
        p.frame = not p.frame
    end
end

local function stepUpOrFall(s, b, nx)
    if blocked(s, nx, b.row, b.row) then
        if blocked(s, nx, b.row - 1, b.row - 1) then return false end
        b.row = b.row - 1
    end
    b.x = nx
    return true
end

local function enterCauldron(s, b)
    local c = s.stage.cauldron
    return b.row == c[2] - 1 and b.x <= c[1] + 1
end

local function spawnCube(s)
    if #s.cubes >= 3 then return end
    local c = s.stage.cauldron
    s.cubes[#s.cubes + 1] = {x=c[1] + 2, row=c[2] - 1, dx=1}
    sound("entity.magma_cube.jump", 1, 0.8)
end

local function moveBarrel(s, b)
    local p = s.steve
    if b.state == "fall" then
        b.row = b.row + 1
        if supported(s, b.x, b.row + 1) then b.state = "roll" end
        return
    end
    if b.state == "ladder" then
        if s.clock % 2 ~= 0 then return end
        b.row = b.row + 1
        if b.row + 1 >= b.ladder.bottom then
            b.state, b.dx, b.lastLadder = "roll", -b.dx, b.ladder
        end
        return
    end
    if s.clock % s.barrelPace ~= 0 then return end
    b.spin = not b.spin
    for _, ladder in ipairs(s.ladders) do
        if ladder.x == b.x and ladder.top == b.row + 1 and b.lastLadder ~= ladder then
            b.lastLadder = ladder
            -- Barrels drop down ladders more often when Steve is below them.
            local chance = math.min(0.6, 0.2 + 0.05 * difficulty(s))
            if p.feet > b.row + 1 then chance = chance + 0.2 end
            if math.random() < chance then
                b.state, b.ladder = "ladder", ladder
                return
            end
        end
    end
    local nx = b.x + b.dx
    if nx < 1 or nx + 1 > W or not stepUpOrFall(s, b, nx) then
        b.dx = -b.dx
        return
    end
    if not supported(s, b.x, b.row + 1) then
        if supported(s, b.x, b.row + 2) then b.row = b.row + 1
        else b.state = "fall" end
    end
end

local function moveCube(s, cube)
    if s.clock % s.cubePace ~= 0 then return end
    cube.frame = not cube.frame
    if cube.ladder then
        cube.row = cube.row + cube.climb
        if cube.row + 1 == cube.ladder.top or cube.row + 1 == cube.ladder.bottom then cube.ladder = nil end
        return
    end
    local p = s.steve
    for _, ladder in ipairs(s.ladders) do
        if not ladder.broken and ladder.x == cube.x and math.random() < 0.35 then
            if ladder.bottom == cube.row + 1 and p.feet < cube.row then
                cube.ladder, cube.climb = ladder, -1; return
            elseif ladder.top == cube.row + 1 and p.feet > cube.row + 1 then
                cube.ladder, cube.climb = ladder, 1; return
            end
        end
    end
    if math.random() < 0.08 then cube.dx = -cube.dx end
    local nx = cube.x + cube.dx
    local row = cube.row
    if nx < 1 or nx + 1 > W or blocked(s, nx, row, row) and blocked(s, nx, row - 1, row - 1) then
        cube.dx = -cube.dx; return
    end
    if blocked(s, nx, row, row) then row = row - 1 end
    if not supported(s, nx, row + 1) then
        if supported(s, nx, row + 2) then row = row + 1 else cube.dx = -cube.dx; return end
    end
    cube.x, cube.row = nx, row
end

local function throwBarrel(s)
    local z = s.stage.zombie
    s.thrown = s.thrown + 1
    local tnt = s.thrown % 4 == 1 or math.random() < 0.12
    s.barrels[#s.barrels + 1] = {x=z[1] - 2, row=z[2] - 1, dx=-1, state="roll", tnt=tnt}
    sound("entity.zombie.attack_wooden_door", 0.9, 0.8 + math.random() * 0.2)
end

local function smash(s, list, i, x, y, points)
    table.remove(list, i)
    s.effects[#s.effects + 1] = {x=x, row=y, t=8}
    addScore(s, points)
    sound("entity.zombie.break_wooden_door", 0.8, 1.2)
end

local function hitChecks(s)
    local p = s.steve
    local top, bottom = p.feet - 2, p.feet - 1
    -- The Mutant Zombie fills four columns and four rows above its girder.
    local z = s.stage.zombie
    if p.x <= z[1] + 3 and z[1] <= p.x + 1 and top <= z[2] - 1 and z[2] - 4 <= bottom then
        return die(s, "Caught by the zombie")
    end
    for i = #s.swords, 1, -1 do
        local sword = s.swords[i]
        if not p.onLadder and overlaps(p.x, top, bottom, sword.x, sword.y, sword.y) then
            table.remove(s.swords, i)
            p.sword = 200
            sound("item.armor.equip_diamond")
        end
    end
    local reachX = p.x + (p.dir > 0 and 1 or -1)
    for _, list in ipairs({s.barrels, s.cubes}) do
        for i = #list, 1, -1 do
            local e = list[i]
            if p.sword and (overlaps(reachX, top - 1, bottom, e.x, e.row, e.row)
                    or overlaps(p.x, top - 1, bottom, e.x, e.row, e.row)) then
                local points = list == s.cubes and 500 or ({300, 500, 800})[math.random(3)]
                smash(s, list, i, e.x, e.row, points)
            elseif overlaps(p.x, top, bottom, e.x, e.row, e.row) then
                return die(s, list == s.cubes and "Burned by magma" or "Hit by a barrel")
            elseif p.jump > 0 and e.row == p.feet and math.abs(e.x - p.x) <= 1 and e.jumped ~= p.jumpId then
                e.jumped = p.jumpId
                addScore(s, 100)
                sound("entity.experience_orb.pickup", 0.7, 1.2)
            end
        end
    end
end

local function update(s)
    s.clock = s.clock + 1
    local level = difficulty(s)
    s.barrelPace = level >= 4 and 1 or level >= 2 and 2 or 3
    s.cubePace = math.max(3, 6 - level)
    if s.clock % 40 == 0 then
        s.bonus = math.max(0, s.bonus - 100)
        if s.bonus == 0 then return die(s, "Out of time") end
    end
    -- The zombie lifts a barrel overhead before every throw.
    s.throwTimer = s.throwTimer - 1
    s.heldBarrel = s.throwTimer <= 14
    s.roar = s.throwTimer > s.throwGap - 8
    if s.throwTimer <= 0 then
        if #s.barrels < 8 then throwBarrel(s) end
        s.throwTimer = math.max(26, 70 - 8 * level) + math.random(0, 20)
        s.throwGap = s.throwTimer
    end
    moveSteve(s)
    if s.phase ~= "playing" then return end
    for i = #s.barrels, 1, -1 do
        local b = s.barrels[i]
        moveBarrel(s, b)
        if b.state == "roll" and enterCauldron(s, b) then
            table.remove(s.barrels, i)
            if b.tnt then spawnCube(s) end
        elseif b.row > H then table.remove(s.barrels, i) end
    end
    for _, cube in ipairs(s.cubes) do moveCube(s, cube) end
    for i = #s.effects, 1, -1 do
        local e = s.effects[i]
        e.t = e.t - 1
        if e.t <= 0 then table.remove(s.effects, i) end
    end
    hitChecks(s)
    local p = s.steve
    if s.phase == "playing" and p.feet == s.stage.goal and not p.onLadder and p.jump == 0 then
        s.phase, s.timer = "cleared", 40
        -- Step up to Alex, leaving room for the heart between them.
        p.x, p.dir, p.walk = s.stage.alex[1] + 5, -1, 0
        addScore(s, s.bonus)
        sound("entity.player.levelup")
    end
end

function game.delay(s)
    if s.phase == "playing" or s.phase == "dying" or s.phase == "cleared" then return 0.05 end
end

function game.step(s)
    if s.phase == "playing" then return update(s) end
    if s.phase ~= "dying" and s.phase ~= "cleared" then return end
    s.timer = s.timer - 1
    if s.timer > 0 then return end
    if s.phase == "cleared" then
        s.stageIndex = s.stageIndex % #stages + 1
        if s.stageIndex == 1 then s.loop = s.loop + 1 end
        loadStage(s)
        s.phase = "playing"
        return
    end
    s.lives = s.lives - 1
    if s.lives <= 0 then
        s.phase = "over"
        if s.score > s.best then s.best, s.newBest = s.score, true; saveBest(s.best) end
        return
    end
    loadStage(s)
    s.phase = "ready"
end

-- Drawing ------------------------------------------------------------------

local function ink(s, colour)
    if s.customPalette then return colour end
    return fallbackInk[colour] or colour
end

local inks = {}
for i = 0, 15 do inks[("%x"):format(i)] = 2 ^ i end

local function stamp(s, view, cx, cy, rows)
    local box = view.box
    local px0, py0 = (cx - view.camX - 1) * 2 + view.ox, (cy - view.camY - 1) * 3 + 1
    for y, row in ipairs(rows) do
        local line = box.canvas[py0 + y - 1]
        if py0 + y - 1 >= 1 and py0 + y - 1 <= box.height then
            for x = 1, #row do
                local px = px0 + x - 1
                if px >= 1 and px <= box.width then line[px] = ink(s, inks[row:sub(x, x)]) end
            end
        end
    end
end

local function layout(f)
    local controls = f.height >= 16 and 2 or 1
    return {header=1, controls=controls, rows=f.height - 1 - controls}
end

local function paint(s, f, L, box)
    local viewW, viewH = f.width, L.rows
    local p = s.steve
    local view = {box=box, ox=1, camX=0, camY=0}
    if viewW >= W then view.ox = 1 + math.floor((viewW - W) / 2) * 2
    else view.camX = math.max(0, math.min(W - viewW, p.x - math.floor(viewW / 2))) end
    if viewH < H then view.camY = math.max(0, math.min(H - viewH, p.feet - math.floor(viewH / 2) - 1)) end
    for py = 1, box.height do
        local line = box.canvas[py]
        for px = 1, box.width do line[px] = colors.black end
    end
    for y = 1, H do
        local row = s.map[y]
        for x = 1, W do
            local c = row:sub(x, x)
            if c == "=" then
                stamp(s, view, x, y, (x + y) % 2 == 0 and art.girderA or art.girderB)
            elseif c == "H" or c == "h" then
                local first = x == 1 or row:sub(x - 1, x - 1) ~= c
                -- Broken ladders miss their middle rungs.
                local broken = c == "h" and cellAt(s, x, y - 1) == c and cellAt(s, x, y + 1) == c
                if not broken then stamp(s, view, x, y, first and art.ladderL or art.ladderR) end
            end
        end
    end
    local stage = s.stage
    stamp(s, view, stage.cauldron[1], stage.cauldron[2] - 1, s.clock % 8 < 4 and art.cauldA or art.cauldB)
    stamp(s, view, stage.alex[1], stage.alex[2] - 2, art.alex)
    local z = stage.zombie
    stamp(s, view, z[1], z[2] - 4, s.roar and art.roaring or art.zombie)
    if s.heldBarrel then stamp(s, view, z[1] - 2, z[2] - 3, art.barrelA) end
    for _, sword in ipairs(s.swords) do stamp(s, view, sword.x, sword.y, art.sword) end
    for _, b in ipairs(s.barrels) do
        local frame = b.spin and "B" or "A"
        stamp(s, view, b.x, b.row, art[(b.tnt and "tnt" or "barrel") .. frame])
    end
    for _, cube in ipairs(s.cubes) do stamp(s, view, cube.x, cube.row, cube.frame and art.magmaB or art.magmaA) end
    for _, e in ipairs(s.effects) do stamp(s, view, e.x, e.row, art.spark) end
    local hidden = s.phase == "dying" and s.timer % 4 < 2
    if not hidden then
        local sprite = p.dir < 0 and left.steve or art.steve
        if p.onLadder and p.x == p.onLadder.x then sprite = p.frame and art.climbB or art.climbA end
        stamp(s, view, p.x, p.feet - 2, sprite)
        if p.sword and p.onLadder and p.x == p.onLadder.x then
            -- On a ladder Steve keeps swinging over his head, left and right.
            stamp(s, view, p.x + (s.clock % 8 < 4 and 0 or 1), p.feet - 3, art.bladeUp)
        elseif p.sword then
            if s.clock % 8 < 4 then
                stamp(s, view, p.x + (p.dir > 0 and 1 or 0), p.feet - 3, art.bladeUp)
            else
                local fx = p.dir > 0 and p.x + 2 or p.x - 1
                stamp(s, view, fx, p.feet - 1, p.dir > 0 and art.bladeFw or left.bladeFw)
            end
        end
    end
    if s.phase == "cleared" then
        stamp(s, view, stage.alex[1] + 2, stage.goal - 2, art.heart)
    end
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

local buttons = {{"left", "<"}, {"right", ">"}, {"up", "^"}, {"down", "v"}, {"jump", "Jump"}}

function game.draw(s, f)
    local L = layout(f)
    local box = arcade.canvas(f, L.header + 1, L.rows)
    paint(s, f, L, box)
    box:render()
    local middle = L.header + math.floor(L.rows / 2)
    if s.phase == "ready" then
        banner(f, middle, s.lives == 3 and s.score == 0 and "Rescue Alex!" or "Lives " .. s.lives, colors.white, colors.red)
        banner(f, middle + 1, "Tap a button", colors.yellow, colors.gray)
    elseif s.phase == "paused" then
        banner(f, middle, "Paused", colors.yellow, colors.gray)
    elseif s.phase == "dying" then
        banner(f, middle, s.cause or "Ouch", colors.white, colors.red)
    elseif s.phase == "cleared" then
        banner(f, middle, "Bonus " .. s.bonus, colors.yellow, colors.gray)
    elseif s.phase == "over" then
        banner(f, middle - 1, "Game over", colors.white, colors.red)
        banner(f, middle, (s.newBest and "New best " or "Score ") .. s.score, colors.yellow, colors.gray)
        if not s.newBest then banner(f, middle + 1, "Best " .. s.best, colors.lightGray, colors.gray) end
    end
    arcade.button(f, 1, 1, 4, 1, "back", "Menu", colors.gray)
    arcade.text(f, 6, 1, tostring(s.score), colors.yellow)
    local over = s.phase == "over"
    local label = over and "New" or s.phase == "playing" and "II" or "Go"
    local right = f.width - #label - 1
    local bonus = "B" .. s.bonus
    arcade.text(f, right - #bonus, 1, bonus, s.bonus <= 1000 and colors.red or colors.lightBlue)
    -- Lives as hearts from the CC font, next to the score.
    arcade.text(f, right - #bonus - 3, 1, string.char(3) .. s.lives, colors.red)
    arcade.button(f, right + 1, 1, #label + 1, 1, over and "new" or "pause", label, colors.blue)
    local top = f.height - L.controls + 1
    for i, button in ipairs(buttons) do
        local x0 = math.floor((i - 1) * f.width / #buttons) + 1
        local x1 = math.floor(i * f.width / #buttons)
        arcade.button(f, x0, top, x1 - x0 + 1, L.controls, button[1], button[2],
            i == 5 and colors.green or i % 2 == 0 and colors.gray or colors.purple)
    end
end

return game
