-- Real main.lua, bot, game, PixelBox and audio controller on a virtual Pocket.
colors = {white=1,orange=2,magenta=4,lightBlue=8,yellow=16,lime=32,pink=64,
    gray=128,lightGray=256,cyan=512,purple=1024,blue=2048,brown=4096,green=8192,red=16384,black=32768}
colors.toBlit = function(color)
    for i = 0, 15 do if color == 2^i then return ("%x"):format(i) end end
    error("Unknown colour")
end
local w, h = 26, 20
local rows, cursorY = {}, 1
local screen = {
    getSize = function() return w, h end, isColor = function() return true end,
    setCursorBlink = function() end, setTextColor = function() end,
    setBackgroundColor = function() end, clear = function() rows = {} end,
    setCursorPos = function(x, y)
        assert(x == 1 and y >= 1 and y <= h)
        cursorY = y
    end,
    blit = function(chars, fg, bg)
        assert(#chars == w and #fg == w and #bg == w)
        rows[cursorY] = chars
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
    click(l.evolutionSlot)
    click(l.collectionCards[3])
    assert(state.players[1].evolutionCardId == "iron_golem")
    click(l.readyButton)
    assert(state.phase == "countdown")
    for _ = 1, 30 do tick() end
    assert(state.phase == "battle" and screenHas("Zombie"))
    assert(requested and requested.binary)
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
    assert(screenHas("NEED 22x17"))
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
dofile("main.lua")
assert(state.exitRequested and stopped > 0)
print("Pocket VS BOT entry, deck, placement, audio, resize and result controls passed")
