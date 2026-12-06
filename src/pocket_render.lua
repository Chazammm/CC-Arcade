local arena = require("src.arena")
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

-- A cell fits a selection mark, the longest playable name and its cost.
local CARD_WIDTH, MIN_HEIGHT = 22, 14

local function cardZone(slot, columns, width, top)
    local col = (slot - 1) % columns
    local y = top + math.floor((slot - 1) / columns)
    return zone(math.floor(col * width / columns) + 1, y, math.floor((col + 1) * width / columns))
end

function render.layoutFor(screen)
    local w, h = ui.monitorSize(screen)
    local layout = layouts[screen]
    if layout and layout.width == w and layout.height == h then return layout end
    local half = math.floor(w / 2)
    local columns = w >= 2 * CARD_WIDTH and 2 or 1
    local handTop = h - 4 / columns + 1
    local pagerY = h - 4
    local pageSize = math.min(#cards.list, math.max(1, pagerY - 4) * columns)
    layout = {
        width = w, height = h, tooSmall = w < CARD_WIDTH or h < MIN_HEIGHT,
        menuWidth = 4,
        arena = zone(1, 4, w, handTop - 1),
        spellToWorld = arena.pocketSpellToWorld,
        collectionCards = {}, cards = {}, collectionPageSize = pageSize,
        evolutionSlot = zone(1, h - 3, w),
        randomButton = zone(1, h - 2, half),
        botDifficultyButton = zone(half + 1, h - 2, w),
        readyButton = zone(1, h - 1, w, h),
        resultButtons = {
            rematch = zone(1, h - 5, w), deck = zone(1, h - 3, w), exit = zone(1, h - 1, w),
        },
    }
    if pageSize < #cards.list then
        layout.collectionPageButtons = { prev = zone(1, pagerY, half), next = zone(half + 1, pagerY, w) }
    end
    layout.arena.compactSprites = w < 40 or h < 30
    for i = 1, pageSize do layout.collectionCards[i] = cardZone(i, columns, w, 4) end
    for i = 1, 4 do layout.cards[i] = cardZone(i, columns, w, handTop) end
    layouts[screen] = layout
    return layout
end

local function button(b, z, text, bg, fg)
    ui.fill(b, z.x1, z.y1, z.x2, z.y2, bg)
    local x = z.x1 + math.floor((z.x2 - z.x1 + 1 - #text) / 2)
    ui.writeText(b, x, z.y1, text, fg or colors.white, bg)
end

local function cardRow(b, z, card, cost, mark, bg, fg, tag)
    local price = ("%gE"):format(cost)
    local priceX = z.x2 - #price + 1
    local nameX = z.x1 + 2
    local tagX
    if tag then
        -- Tight rows can drop the padding after the mark and before the tag.
        tagX = math.min(nameX + #card.name + 1, priceX - #tag - 1)
        nameX = math.max(z.x1 + 1, math.min(nameX, tagX - #card.name - 1))
    end
    ui.fill(b, z.x1, z.y1, z.x2, z.y2, bg)
    ui.writeText(b, z.x1, z.y1, mark, colors.white, bg)
    ui.writeText(b, nameX, z.y1, card.name, fg or colors.white, bg)
    if tag then ui.writeText(b, tagX, z.y1, tag, colors.purple, colors.black) end
    ui.writeText(b, priceX, z.y1, price, fg or colors.lime, bg)
end

local function message(b, y, text)
    local lines = ui.wrapWords(text, b.width)
    for i = 1, math.min(2, #lines) do
        ui.centered(b, y + i - 1, lines[i], colors.yellow)
    end
end

local function drawLobby(b, state, l)
    local p = state.players[1]
    local selected = {}
    for _, id in ipairs(p.deck) do selected[id] = true end
    ui.writeText(b, 1, 1, "Menu", colors.white, colors.gray)
    ui.writeText(b, 7, 1, "VS BOT  Deck " .. #p.deck .. "/8", colors.white)
    local prompt = p.feedback or (p.evolutionSelecting and "Pick an Evo from your deck" or "Tap cards to build a deck")
    message(b, 2, prompt)
    local page, pages, offset = cards.collectionPage(p.collectionPage, l.collectionPageSize)
    for i, z in ipairs(l.collectionCards) do
        local card = cards.list[offset + i]
        if card then
            local prefix = selected[card.id] and "+" or " "
            local bg = selected[card.id] and colors.green or colors.gray
            if p.evolutionCardId == card.id then prefix, bg = "*", colors.purple end
            local tag = cards.hasEvolution(card) and "[EVO]" or nil
            cardRow(b, z, card, card.cost, prefix, bg, nil, tag)
        end
    end
    if l.collectionPageButtons then
        button(b, l.collectionPageButtons.prev, "< Prev", colors.blue)
        button(b, l.collectionPageButtons.next, ("Next %d/%d >"):format(page, pages), colors.blue)
    end
    local evo = cards.get(p.evolutionCardId)
    local evoLabel = p.evolutionSelecting and "Cancel" or (evo and evo.name or "Select")
    button(b, l.evolutionSlot, "Evo: " .. evoLabel, colors.purple)
    button(b, l.randomButton, "Random deck", colors.cyan, colors.black)
    button(b, l.botDifficultyButton, "Bot: " .. state.botDifficulty, colors.gray)
    button(b, l.readyButton, "Play VS BOT", #p.deck == 8 and colors.green or colors.gray)
end

local function drawBattle(b, state, l)
    local p = state.players[1]
    local clock = util.formatTime(state.timeLeft)
    if state.tiebreaker then clock = "TIE" elseif state.overtime then clock = "OT" .. clock end
    local spendable = p.emeralds + 0.0001 -- Same tolerance as Game.playCardFromSlot.
    local shownEmeralds = math.floor(spendable * 10) / 10
    local status = ("%s %d-%d E %.1f"):format(clock, p.towersDestroyed, state.players[2].towersDestroyed, shownEmeralds)
    ui.writeText(b, 1, 1, "Menu", colors.white, colors.gray)
    ui.writeText(b, b.width - #status + 1, 1, status, colors.lime)
    local selected
    for i, z in ipairs(l.cards) do
        local id = p.hand[i]
        local card, evolved = Game.getActiveCardForPlayer(state, 1, id)
        if card then
            local cost = card.cost
            local bg = i == p.selectedSlot and colors.blue or colors.gray
            local fg = spendable >= cost and colors.white or colors.lightGray
            local mark = evolved and "*" or (i == p.selectedSlot and ">" or " ")
            cardRow(b, z, card, cost, mark, bg, fg)
            if i == p.selectedSlot then selected = card end
        end
    end
    local hint
    if state.phase == "countdown" then hint = "Starting in " .. math.ceil(state.countdown)
    elseif state.tiebreaker then hint = "Tiebreaker"
    elseif p.feedback then hint = p.feedback
    elseif selected then hint = selected.name .. " > tap arena"
    else
        local nextCard = Game.getActiveCardForPlayer(state, 1, p.queue[1])
        hint = nextCard and "Next: " .. nextCard.name
    end
    message(b, 2, hint)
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
        local y = math.max(1, math.floor(b.height / 2))
        if b.width >= 16 and y > 1 then ui.centered(b, y - 1, "SCREEN TOO SMALL", colors.yellow) end
        local size = ("%dx%d"):format(CARD_WIDTH, MIN_HEIGHT)
        local hint = b.width >= #size + 5 and "NEED " .. size or size
        ui.centered(b, y, hint:sub(1, b.width), colors.white)
    elseif state.phase == "lobby" then
        drawLobby(b, state, l)
    elseif state.phase == "result" then
        local result = state.winner == 1 and "Victory" or state.winner == 2 and "Bot wins" or "Draw"
        ui.centered(b, 3, result, state.winner == 1 and colors.lime or colors.yellow)
        message(b, 5, state.resultReason)
        ui.centered(b, 7, ("Towers  %d - %d"):format(state.players[1].towersDestroyed, state.players[2].towersDestroyed), colors.white)
        button(b, l.resultButtons.rematch, "Rematch", colors.green)
        button(b, l.resultButtons.deck, "Edit deck", colors.blue)
        button(b, l.resultButtons.exit, "Arcade menu", colors.gray)
    end
    ui.flush(b, screen)
end

return render
