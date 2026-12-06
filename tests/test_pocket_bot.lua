-- Real main.lua, bot, game, PixelBox and audio controller on a virtual Pocket.
colors = {white=1,orange=2,magenta=4,lightBlue=8,yellow=16,lime=32,pink=64,
    gray=128,lightGray=256,cyan=512,purple=1024,blue=2048,brown=4096,green=8192,red=16384,black=32768}
colors.toBlit = function(color)
    for i = 0, 15 do if color == 2^i then return ("%x"):format(i) end end
    error("Unknown colour")
end
local w, h = 26, 20
local rows, foreground, background = {}, {}, {}
local cursorY = 1
local screen = {
    getSize = function() return w, h end, isColor = function() return true end,
    setCursorBlink = function() end, setTextColor = function() end,
    setBackgroundColor = function() end, clear = function() rows, foreground, background = {}, {}, {} end,
    setCursorPos = function(x, y)
        assert(x == 1 and y >= 1 and y <= h)
        cursorY = y
    end,
    blit = function(chars, fg, bg)
        assert(#chars == w and #fg == w and #bg == w)
        rows[cursorY], foreground[cursorY], background[cursorY] = chars, fg, bg
    end,
}
window = { create = function(parent, x, y, width, height)
    assert(parent == screen and x == 1 and width == w and y + height - 1 <= h)
    local line = 1
    return {
        getSize = function() return width, height end, getBackgroundColor = function() return colors.black end,
        setBackgroundColor = function() end, clear = function() end,
        setCursorPos = function(sx, sy) assert(sx == 1 and sy >= 1 and sy <= height); line = sy end,
        blit = function(chars, fg, bg)
            parent.setCursorPos(1, y + line - 1)
            parent.blit(chars, fg, bg)
        end,
    }
end }
pocket = {}
term = { current = function() return screen end }
local sounds, audio, stopped = 0, 0, 0
local speaker = {
    playSound = function() sounds = sounds + 1; return true end,
    playAudio = function(samples) assert(#samples > 0); audio = audio + 1; return true end,
    stop = function() stopped = stopped + 1 end,
}
local attached = true
peripheral = {
    getType = function(name) assert(name == "back"); return attached and "speaker" or nil end,
    wrap = function(name) assert(name == "back" and attached); return speaker end,
}
local requested
http = { request = function(options) requested = options; return true end }
package.preload["cc.audio.dfpwm"] = function()
    return { make_decoder = function() return function() return {0, 1, -1} end end }
end

local Game = require("src.game")
local new = Game.new
local state
Game.new = function(...) state = new(...); return state end
local render = require("src.pocket_render")
local hardware = require("src.hardware")
assert(hardware.init(true).musicSpeakerName == "back")
attached = false
assert(hardware.init(true).speaker == nil)
attached = true
local l = render.layoutFor(screen)
local function click(z)
    coroutine.yield("mouse_click", 1, z.x1, z.y1)
end
local timer, millis = 0, 0
os.startTimer = function() timer = timer + 1; return timer end
os.epoch = function() return millis end
local function tick()
    millis = millis + 100
    coroutine.yield("timer", timer)
end
local function screenHas(text)
    for _, row in pairs(rows) do if row:find(text, 1, true) then return true end end
end
-- Every rendered collection cell must name exactly the card its click selects.
local cards = require("src.cards")
local function zoneText(z)
    return rows[z.y1]:sub(z.x1, z.x2)
end
local function battleHint()
    return (rows[2] .. " " .. rows[3]):gsub("%s+", " ")
end
local function noTildes()
    assert(not screenHas("~"), "Pocket GUI contains a truncated label")
end
local function checkCollectionRow(z, card, mark)
    local label = zoneText(z)
    local price = ("%gE"):format(card.cost)
    assert(label:sub(1, 1) == mark and label:sub(-#price - 1) == " " .. price, label)
    assert(label:find(card.name, 1, true), ("Missing '%s' at %dx%d"):format(card.name, w, h))
    local first, last = label:find("[EVO]", 1, true)
    if cards.hasEvolution(card) then
        local gap = #label >= #card.name + #price + #"[EVO]" + 3 and " " or ""
        assert(first and label:find(card.name .. gap .. "[EVO]", 1, true), label)
        first, last = z.x1 + first - 1, z.x1 + last - 1
        local purple = colors.toBlit(colors.purple)
        assert(foreground[z.y1]:sub(first, last) == purple:rep(5), label)
        assert(not background[z.y1]:sub(first, last):find(purple, 1, true), label)
    else
        assert(not first, label)
    end
end
local function checkLabels(width, height)
    w, h = width, height
    screen.clear()
    local game = Game.new()
    Game.setGameMode(game, "bot", 1)
    local player = game.players[1]
    local layout = render.layoutFor(screen)
    assert(not layout.tooSmall)
    for i, card in ipairs(cards.list) do
        local slot = (i - 1) % #layout.collectionCards + 1
        if slot == 1 and i > 1 then
            local nextPage = layout.collectionPageButtons.next
            Game.handleTouch(game, 1, nextPage.x1, nextPage.y1, layout)
        end
        local z = layout.collectionCards[slot]
        render.draw(screen, game)
        checkCollectionRow(z, card, " ")
        noTildes()
        Game.handleTouch(game, 1, z.x2, z.y2, layout)
        assert(player.deck[1] == card.id)
        render.draw(screen, game)
        checkCollectionRow(z, card, "+")
        if cards.hasEvolution(card) then
            assert(Game.setEvolutionCard(game, 1, card.id))
            render.draw(screen, game)
            checkCollectionRow(z, card, "*")
        end
        noTildes()
        Game.handleTouch(game, 1, z.x1, z.y1, layout)
    end
    -- Widen on the last page. One page can now fit the entire catalog;
    -- its first and last click must still resolve to the displayed cards.
    w, h = 51, 23
    local expanded = render.layoutFor(screen)
    render.draw(screen, game)
    assert(not expanded.collectionPageButtons)
    for _, index in ipairs({1, #cards.list}) do
        local z = expanded.collectionCards[index]
        assert(zoneText(z):find(cards.list[index].name, 1, true))
        Game.handleTouch(game, 1, z.x1, z.y1, expanded)
        assert(player.deck[#player.deck] == cards.list[index].id)
    end
    w, h = width, height
    Game.startCountdown(game)
    for _ = 1, 30 do Game.update(game, 0.1) end
    assert(game.phase == "battle")
    for _, card in ipairs(cards.list) do
        player.hand[1], player.evolutionCardId = card.id, nil
        local function checkHand()
            local active, evolved = Game.getActiveCardForPlayer(game, 1, card.id)
            local cost = Game.getCardPlayCost(game, 1, card.id)
            player.selectedSlot = 1
            render.draw(screen, game)
            local label = zoneText(layout.cards[1])
            assert(label:find(active.name, 1, true) and label:find(("%gE"):format(cost), 1, true), label)
            assert(not label:find("[EVO]", 1, true), label)
            if evolved then assert(label:find("*", 1, true), label) end
            assert(battleHint():find(active.name .. " > tap arena", 1, true), battleHint())
            player.selectedSlot, player.queue[1] = nil, card.id
            render.draw(screen, game)
            assert(battleHint():find("Next: " .. active.name, 1, true), battleHint())
            noTildes()
        end
        checkHand()
        if cards.hasEvolution(card.id) then
            player.evolutionCardId = card.id
            player.evolutionProgress = cards.evolutionCycles(card.id)
            checkHand()
        end
    end
    player.feedback = "Baby Ender Dragon SET AS EVOLUTION"
    render.draw(screen, game)
    local hint = (rows[2] .. " " .. rows[3]):gsub("%s+", " ")
    assert(hint:find(player.feedback, 1, true), hint)
end
local function checkTowerAim(width, height)
    w, h = width, height
    local layout = render.layoutFor(screen)
    local rect = layout.arena
    local field = require("config").ARENA
    for _, spellId in ipairs({"arrows", "falling_anvil"}) do
        local game = Game.new()
        Game.setGameMode(game, "bot", 1)
        Game.startCountdown(game)
        for _ = 1, 30 do Game.update(game, 0.1) end
        local player = game.players[1]
        local spell = cards.get(spellId).spell
        local function cast(x, y)
            player.hand[1], player.emeralds = spellId, 10
            Game.handleTouch(game, 1, layout.cards[1].x1, layout.cards[1].y1, layout)
            Game.handleTouch(game, 1, x, y, layout)
            assert(player.selectedSlot == nil and player.emeralds == 10 - cards.get(spellId).cost, "Spell was not played")
            for _ = 1, math.ceil((spell.delay or 0) * 10) do Game.update(game, 0.1) end
        end
        cast(math.floor((rect.x1 + rect.x2) / 2), math.floor((rect.y1 + rect.y2) / 2))
        local tested = 0
        for _, tower in ipairs(game.entitiesByOwner[2]) do
            assert(tower.hp == tower.maxHp, "Off-target cast hit a tower")
            local sx = rect.x1 + math.floor(tower.x / field.width * (rect.x2 - rect.x1 + 1))
            local sy = rect.y1 + math.floor(tower.y / field.height * (rect.y2 - rect.y1 + 1))
            cast(sx, sy)
            local damage = tower.maxHp - tower.hp
            assert(math.abs(damage - spell.damage * spell.towerMultiplier) < 1e-6,
                ("%s missed %s at %dx%d"):format(spellId, tower.towerType, w, h))
            if tower.towerType == "king" and width % 2 == 0 then
                local previousHp = tower.hp
                cast(sx - 1, sy)
                assert(tower.hp < previousHp, "Both centre columns must reach the King Tower")
            end
            tested = tested + 1
        end
        assert(tested == 3)
    end
end
for _, size in ipairs({{26,20}, {22,14}, {23,17}, {43,20}, {44,20}, {51,23}}) do
    checkLabels(size[1], size[2])
    checkTowerAim(size[1], size[2])
end
w, h = 26, 20
printError = function(message) error(message, 0) end
local events = coroutine.create(function()
    assert(state.gameMode == "bot" and state.botPlayerId == 2 and #state.players[2].deck == 8)
    assert(screenHas("Play VS BOT"))
    click(l.readyButton)
    assert(state.phase == "lobby" and screenHas("SELECT EXACTLY 8 CARDS"))
    click(l.collectionPageButtons.next)
    assert(state.players[1].collectionPage == 2)
    click(l.collectionPageButtons.prev)
    click(l.botDifficultyButton)
    assert(state.botDifficulty == "hard")
    coroutine.yield("monitor_touch", "left", 1, 3)
    coroutine.yield("mouse_click", 2, 1, 3)
    assert(#state.players[1].deck == 0)
    for i = 1, 8 do click(l.collectionCards[i]) end
    local deck = table.concat(state.players[1].deck, ",")
    click(l.evolutionSlot)
    click(l.evolutionSlot)
    assert(not state.players[1].evolutionSelecting and #state.players[1].deck == 8)
    click(l.evolutionSlot)
    click(l.collectionCards[1])
    assert(state.players[1].evolutionSelecting and screenHas("HAS NO EVOLUTION"))
    click(l.collectionPageButtons.next)
    click(l.collectionCards[1]) -- Spider has an Evo and is outside this deck.
    assert(state.players[1].evolutionSelecting and screenHas("ADD CARD TO DECK FIRST"))
    click(l.collectionPageButtons.prev)
    click(l.collectionCards[3])
    assert(state.players[1].evolutionCardId == "iron_golem" and table.concat(state.players[1].deck, ",") == deck)
    attached = false
    coroutine.yield("peripheral_detach", "back")
    click(l.readyButton)
    assert(state.phase == "countdown")
    for _ = 1, 30 do tick() end
    assert(state.phase == "battle" and screenHas("Zombie"))
    assert(not requested)
    attached = true
    coroutine.yield("peripheral", "back")
    assert(requested and requested.binary)
    local firstRequest = requested
    coroutine.yield("peripheral", "back")
    assert(requested == firstRequest, "Repeated attachment restarted the stream")
    local first, last = requested.headers.Range:match("bytes=(%d+)%-(%d+)")
    coroutine.yield("http_success", requested.url, {
        getResponseCode = function() return 206 end,
        getResponseHeaders = function()
            return {["Content-Range"] = ("bytes %s-%s/%d"):format(first, last, tonumber(last) + 1)}
        end,
        read = function(n) return string.rep("a", n) end, close = function() end,
    })
    local before = audio
    assert(before > 0)
    coroutine.yield("speaker_audio_empty", "other")
    assert(audio == before)
    coroutine.yield("speaker_audio_empty", "back")
    assert(audio > before and sounds > 0)

    -- Resize down and back. Invisible targets must not consume input.
    w, h = 18, 12
    coroutine.yield("term_resize")
    assert(screenHas("NEED 22x14"))
    click(render.layoutFor(screen).cards[1])
    assert(state.players[1].selectedSlot == nil)
    w, h = 26, 20
    coroutine.yield("term_resize")
    click(l.cards[1])
    assert(state.players[1].selectedSlot == 1)
    coroutine.yield("mouse_click", 1, 8, 15)
    assert(state.players[1].hand[1] ~= "zombie")
    attached = false
    coroutine.yield("peripheral_detach", "back")
    before = audio
    tick()
    assert(before == audio)
    attached = true
    coroutine.yield("peripheral", "back")
    coroutine.yield("speaker_audio_empty", "back")
    assert(audio > before)

    local player = state.players[1]
    player.emeralds = 4 + 2.7 / 2.8
    click(l.cards[3])
    assert(screenHas("E 4.9"))
    coroutine.yield("mouse_click", 1, 8, 15)
    assert(player.feedback == "NOT ENOUGH EMERALDS" and player.selectedSlot == 3)
    tick()
    assert(screenHas("E 5.0"))
    coroutine.yield("mouse_click", 1, 8, 15)
    assert(player.hand[3] ~= "iron_golem" and player.selectedSlot == nil)

    for _ = 1, 100 do tick() end
    assert(Game.getMatchStats(state, 2).cardsPlayed > 0, "Bot never played a card")
    for _ = 1, 3200 do
        if state.phase == "result" then break end
        tick()
    end
    assert(state.phase == "result" and screenHas("Rematch"), "Pocket match did not finish")
    click(l.resultButtons.rematch)
    assert(state.phase == "countdown" and state.players[1].hand[1] == "zombie")
    Game.finish(state, 2, "KING TOWER")
    coroutine.yield("term_resize")
    click(l.resultButtons.deck)
    assert(state.phase == "lobby" and state.gameMode == "bot")
    click(l.randomButton)
    assert(#state.players[1].deck == 8)
    Game.finish(state, nil, "DRAW")
    coroutine.yield("term_resize")
    assert(screenHas("Draw"))
    click(l.resultButtons.exit)
end)
os.pullEventRaw = function()
    local ok, event, a, b, c = coroutine.resume(events)
    assert(ok, event)
    assert(event, "Application did not exit")
    return event, a, b, c
end
assert(loadfile("main.lua"))("royale")
assert(state.exitRequested and stopped > 0)
print("Pocket VS BOT entry, deck, placement, audio, resize and result controls passed")
