local cards = require("src.cards")
local Game = require("src.game")
local pixelArena = require("src.pixel_arena")
local ui = require("src.ui_buffer")
local util = require("src.util")

local render = {}
local buffers = setmetatable({}, { __mode = "k" })
local layouts = setmetatable({}, { __mode = "k" })

local function zone(x1, y1, x2, y2)
    return { x1 = x1, y1 = y1, x2 = x2, y2 = y2 or y1 }
end

function render.layoutFor(screen)
    local w, h = ui.monitorSize(screen)
    local layout = layouts[screen]
    if layout and layout.width == w and layout.height == h then return layout end
    local half = math.floor(w / 2)
    layout = {
        width = w, height = h, tooSmall = w < 22 or h < 17,
        arena = zone(1, 3, w, h - 2),
        collectionCards = {}, cards = {},
        collectionPageButtons = { prev = zone(1, 11, half), next = zone(half + 1, 11, w) },
        evolutionSlot = zone(1, h - 4, w),
        randomButton = zone(1, h - 2, half),
        botDifficultyButton = zone(half + 1, h - 2, w),
        readyButton = zone(1, h, w),
        resultButtons = {
            rematch = zone(1, h - 5, w), deck = zone(1, h - 3, w), exit = zone(1, h - 1, w),
        },
    }
    layout.arena.compactSprites = w < 40 or h < 30
    for i = 1, 16 do
        local left = i % 2 == 1
        local y = 3 + math.floor((i - 1) / 2)
        layout.collectionCards[i] = zone(left and 1 or half + 1, y, left and half or w)
    end
    for i = 1, 4 do
        local left = i % 2 == 1
        local y = h - 1 + math.floor((i - 1) / 2)
        layout.cards[i] = zone(left and 1 or half + 1, y, left and half or w)
    end
    layouts[screen] = layout
    return layout
end

local function button(b, z, text, bg, fg)
    ui.fill(b, z.x1, z.y1, z.x2, z.y2, bg)
    text = util.truncate(text, z.x2 - z.x1 + 1)
    local x = z.x1 + math.floor((z.x2 - z.x1 + 1 - #text) / 2)
    ui.writeText(b, x, z.y1, text, fg or colors.white, bg)
end

local function drawLobby(b, state, l)
    local p = state.players[1]
    local selected = {}
    for _, id in ipairs(p.deck) do selected[id] = true end
    ui.centered(b, 1, "VS BOT  |  Deck " .. #p.deck .. "/8", colors.white)
    local prompt = p.feedback or (p.evolutionSelecting and "Pick an Evo from your deck" or "Tap cards to build a deck")
    ui.centered(b, 2, util.truncate(prompt, b.width), colors.yellow)
    local page = p.collectionPage
    for i, z in ipairs(l.collectionCards) do
        local card = cards.list[(page - 1) * #l.collectionCards + i]
        if card then
            local prefix = selected[card.id] and "+" or " "
            local bg = selected[card.id] and colors.green or colors.gray
            if p.evolutionCardId == card.id then prefix, bg = "*", colors.purple end
            button(b, z, prefix .. card.name, bg)
        end
    end
    button(b, l.collectionPageButtons.prev, "< Prev", colors.blue)
    button(b, l.collectionPageButtons.next, ("Next %d/%d >"):format(page, math.ceil(#cards.list / 16)), colors.blue)
    local evo = cards.get(p.evolutionCardId)
    button(b, l.evolutionSlot, "Evo: " .. (evo and evo.name or "Select"), colors.purple)
    button(b, l.randomButton, "Random deck", colors.cyan, colors.black)
    button(b, l.botDifficultyButton, "Bot: " .. state.botDifficulty, colors.gray)
    button(b, l.readyButton, "Play VS BOT", #p.deck == 8 and colors.green or colors.gray)
end

local function drawBattle(b, state, l)
    local p = state.players[1]
    local clock = util.formatTime(state.timeLeft)
    if state.tiebreaker then clock = "TIE" elseif state.overtime then clock = "OT " .. clock end
    local status = ("%s  %d-%d  E %.1f"):format(clock, p.towersDestroyed, state.players[2].towersDestroyed, p.emeralds)
    ui.centered(b, 1, status, colors.lime)
    local selected = p.selectedSlot and cards.get(p.hand[p.selectedSlot])
    local nextCard = cards.get(p.queue[1])
    local hint = selected and (selected.name .. " > tap arena") or (nextCard and "Next: " .. nextCard.name)
    if state.phase == "countdown" then hint = "Starting in " .. math.ceil(state.countdown)
    elseif state.tiebreaker then hint = "Tiebreaker"
    elseif p.feedback then hint = p.feedback end
    ui.centered(b, 2, util.truncate(hint or "", b.width), colors.yellow)
    for i, z in ipairs(l.cards) do
        local id = p.hand[i]
        local card, evolved = Game.getActiveCardForPlayer(state, 1, id)
        if card then
            local cost = Game.getCardPlayCost(state, 1, id)
            local bg = i == p.selectedSlot and colors.blue or colors.gray
            local fg = p.emeralds + 0.0001 >= cost and colors.white or colors.lightGray
            button(b, z, ("%g %s%s"):format(cost, evolved and "*" or "", card.name), bg, fg)
        end
    end
end

function render.draw(screen, state)
    local l = render.layoutFor(screen)
    local live = not l.tooSmall and (state.phase == "battle" or state.phase == "countdown")
    local b = ui.newBuffer(l.width, l.height, colors.white, colors.black, live and l.arena, buffers[screen])
    buffers[screen] = b
    if live then
        drawBattle(b, state, l)
        ui.flush(b, screen, l.arena)
        pixelArena.draw(screen, state, 1, l.arena)
        return
    end
    pixelArena.invalidate(screen)
    if l.tooSmall then
        ui.drawSizeWarning(b, 22, 17)
    elseif state.phase == "lobby" then
        drawLobby(b, state, l)
    elseif state.phase == "result" then
        local result = state.winner == 1 and "Victory" or state.winner == 2 and "Bot wins" or "Draw"
        ui.centered(b, 3, result, state.winner == 1 and colors.lime or colors.yellow)
        ui.centered(b, 5, util.truncate(state.resultReason or "", b.width), colors.lightGray)
        ui.centered(b, 7, ("Towers  %d - %d"):format(state.players[1].towersDestroyed, state.players[2].towersDestroyed), colors.white)
        button(b, l.resultButtons.rematch, "Rematch", colors.green)
        button(b, l.resultButtons.deck, "Edit deck", colors.blue)
        button(b, l.resultButtons.exit, "Exit", colors.gray)
    end
    ui.flush(b, screen)
end

return render
