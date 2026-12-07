-- Refuse to load mixed-version modules after an interrupted installation.
-- Also guards manual 'main'/'admin' launches which bypass startup.lua.
if fs and fs.exists and fs.exists(".cc_royale_installing") then
    error("CC-Minecraft Royale update incomplete: rerun install.lua before launching", 0)
end

if pocket and (...) ~= "royale" then
    require("src.console").run()
    return
end

local config = require("config")
local hardware = require("src.hardware")
local Game = require("src.game")
local pocketMode = pocket ~= nil
local render = pocketMode and require("src.pocket_render") or require("src.render")
local Bot = require("src.bot")
local Music = require("src.music")

local hw = hardware.init(pocketMode)

local state = Game.new(function(name, volume, pitch)
    hardware.playSound(hw, name, volume, pitch)
end)

local bot = Bot.new(2)
local music = Music.new(hw.musicSpeaker, hw.musicSpeakerName)
music.volume = (config.MUSIC and config.MUSIC.volume) or music.volume
local previousMode = state.gameMode
local previousPhase = state.phase
local previousMusicPhase = state.phase
local savedHumanSide = {}

local function copyList(list)
    local out = {}
    for i, value in ipairs(list or {}) do out[i] = value end
    return out
end

local function saveHumanSide(playerId)
    local player = state.players[playerId]
    savedHumanSide[playerId] = {
        deck = copyList(player.deck),
        hand = copyList(player.hand),
        queue = copyList(player.queue),
        selectedSlot = player.selectedSlot,
        evolutionCardId = player.evolutionCardId,
        evolutionProgress = player.evolutionProgress,
    }
end

local function restoreHumanSide(playerId)
    local saved = savedHumanSide[playerId]
    if not saved then return end

    local player = state.players[playerId]
    player.deck = copyList(saved.deck)
    player.hand = copyList(saved.hand)
    player.queue = copyList(saved.queue)
    player.selectedSlot = saved.selectedSlot
    player.evolutionCardId = saved.evolutionCardId
    player.evolutionProgress = saved.evolutionProgress or 0
    savedHumanSide[playerId] = nil
end

local function syncBot()
    Bot.setDifficulty(bot, state.botDifficulty or "normal")

    local desiredBotPlayerId = state.botPlayerId or 2
    local botSideChanged = bot.playerId ~= desiredBotPlayerId

    if previousMode == "bot"
        and state.gameMode ~= "bot"
        and state.phase == "lobby"
    then
        restoreHumanSide(bot.playerId)
    end

    if botSideChanged then
        if previousMode == "bot" and state.phase == "lobby" then
            restoreHumanSide(bot.playerId)
        end
        bot.playerId = desiredBotPlayerId
    end

    if state.gameMode == "bot" then
        if (previousMode ~= "bot" or botSideChanged) and state.phase == "lobby" then
            saveHumanSide(bot.playerId)
            Bot.prepare(bot, state)
        end

        if state.phase == "countdown" or state.phase == "battle" then
            if state.phase == "countdown" and previousPhase ~= "countdown" then
                Bot.beginMatch(bot)
            end
            bot.enabled = true
        elseif state.phase == "lobby" or state.phase == "result" then
            bot.enabled = false
        end
    else
        bot.enabled = false
    end

    previousMode = state.gameMode
    previousPhase = state.phase
end

local function syncMusic()
    if state.phase == "battle" and not music.active and (music.available or previousMusicPhase ~= "battle") then
        if not config.MUSIC or config.MUSIC.enabled ~= false then
            Music.start(music)
        end
    elseif state.phase ~= "battle" and previousMusicPhase == "battle" then
        -- A dedicated second speaker can be stopped immediately without
        -- clipping victory/defeat SFX on the primary speaker.
        local dedicatedMusicSpeaker = hw.speakerNames
            and #hw.speakerNames >= 2
        Music.stop(music, dedicatedMusicSpeaker)
    end

    previousMusicPhase = state.phase
end

local function nowSeconds()
    if os.epoch then
        return os.epoch("utc") / 1000
    end
    return os.clock()
end

local lastRenderError = nil

local function reportRenderError(err)
    local message = tostring(err or "unknown render error")
    if message == lastRenderError then return end
    lastRenderError = message
    if printError then
        printError("Arena render error: " .. message)
    else
        print("Arena render error: " .. message)
    end
end

local function redraw()
    local firstError = nil
    for playerId = 1, #hw.monitors do
        local ok, err = pcall(
            render.draw,
            hw.monitors[playerId],
            state,
            playerId,
            hw.monitorNames[playerId]
        )
        if not ok and not firstError then
            firstError = err
        end
    end

    if firstError then
        reportRenderError(firstError)
        return false
    end

    lastRenderError = nil
    return true
end

local function refreshHardware()
    local ok, refreshed = pcall(hardware.init, pocketMode)
    if not ok or not refreshed then
        reportRenderError(ok and "hardware rediscovery failed" or refreshed)
        return false
    end

    hw = refreshed
    music.speaker = hw.musicSpeaker
    music.speakerName = hw.musicSpeakerName
    Music.refreshAvailability(music)
    syncMusic()
    return true
end

local function isArenaMonitor(name)
    return name == hw.monitorNames[1] or name == hw.monitorNames[2]
end

local tickTimer = os.startTimer(config.TICK_RATE)
local lastTick = nowSeconds()
local tickAccumulator = 0
local MAX_CATCHUP_STEPS = 5

if pocketMode then
    Game.setGameMode(state, "bot", 1)
    syncBot()
end
redraw()

while true do
    local event = { os.pullEventRaw() }
    local name = event[1]

    Music.handleEvent(music, event)

    if name == "terminate" or (pocketMode and name == "key" and event[2] == keys.q) then
        break

    elseif (pocketMode and name == "mouse_click" and event[2] == 1)
        or (not pocketMode and name == "monitor_touch")
    then
        local x = event[3]
        local y = event[4]
        local playerId = pocketMode and 1 or hardware.playerForMonitor(hw, event[2])

        if playerId then
            local ok, layout = pcall(render.layoutFor, hw.monitors[playerId])
            if ok then
                if pocketMode and not layout.tooSmall and state.phase ~= "result"
                    and y == 1 and x >= 1 and x <= layout.menuWidth then
                    state.exitRequested = true
                else
                    Game.handleTouch(state, playerId, x, y, layout)
                end
            else
                -- A queued touch may outlive the peripheral that emitted it.
                reportRenderError(layout)
            end
            if state.exitRequested then
                break
            end
            syncBot()
            redraw()
        end

    elseif pocketMode and name == "term_resize" then
        redraw()

    elseif not pocketMode and name == "monitor_resize" then
        local monitorName = event[2]
        if isArenaMonitor(monitorName) then
            redraw()
        end

    elseif name == "peripheral" or name == "peripheral_detach" then
        -- Ignore unrelated modem/inventory/etc. events. Arena monitors and
        -- speakers still trigger rediscovery so chunk/network reconnects are
        -- adopted without restarting the game.
        if hardware.shouldRefreshForPeripheral(hw, name, event[2])
            and refreshHardware()
        then
            redraw()
        end

    elseif name == "timer" and event[2] == tickTimer then
        local phaseBeforeTick = state.phase
        local feedback1Before = state.players[1].feedback
        local feedback2Before = state.players[2].feedback

        local current = nowSeconds()
        local elapsed = current - lastTick
        lastTick = current

        if elapsed <= 0 then elapsed = config.TICK_RATE end

        -- Gameplay uses a bounded fixed timestep. A temporary CC/HTTP/audio
        -- stall must not turn into one giant physics/combat jump that can skip
        -- river collision, cooldown cadence or short-lived effects.
        local maxCatchup = config.TICK_RATE * MAX_CATCHUP_STEPS
        tickAccumulator = math.min(
            tickAccumulator + elapsed,
            maxCatchup
        )

        local steps = 0
        while tickAccumulator + 1e-9 >= config.TICK_RATE
            and steps < MAX_CATCHUP_STEPS
        do
            Game.update(state, config.TICK_RATE)
            syncBot()
            Bot.update(bot, state, config.TICK_RATE)

            tickAccumulator = tickAccumulator - config.TICK_RATE
            steps = steps + 1
        end

        -- Drop sub-millisecond floating-point residue after catch-up.
        if tickAccumulator < 1e-9 then tickAccumulator = 0 end

        syncMusic()
        Music.pump(music)

        tickTimer = os.startTimer(config.TICK_RATE)

        local liveArena = state.phase == "battle"
            or state.phase == "countdown"
        local uiChanged = state.phase ~= phaseBeforeTick
            or state.players[1].feedback ~= feedback1Before
            or state.players[2].feedback ~= feedback2Before

        if liveArena or uiChanged then redraw() end
    end
end

if os.cancelTimer then os.cancelTimer(tickTimer) end
Music.stop(music, true)
hardware.clear(hw)
