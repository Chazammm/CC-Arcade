-- Pocket terminal drawing, input and game lifecycle shared by the arcade games.
local ui = require("src.ui_buffer")
local pixelbox = require("lib.pixelbox_lite")
local arcade = {}

function arcade.text(frame, x, y, text, fg, bg)
    ui.writeText(frame, x, y, text, fg or colors.white, bg)
end

function arcade.zone(frame, x, y, width, height, id)
    frame.actions[#frame.actions + 1] = {x=x, y=y, w=width, h=height, id=id}
end

function arcade.button(frame, x, y, width, height, id, label, bg, fg)
    ui.fill(frame, x, y, x + width - 1, y + height - 1, bg)
    arcade.text(frame, x + math.floor((width - #label) / 2),
        y + math.floor((height - 1) / 2), label, fg, bg)
    arcade.zone(frame, x, y, width, height, id)
end

function arcade.grid(frame, columns, rows)
    local cw = math.min(3, math.floor(frame.width / columns))
    local ch = math.min(2, math.floor((frame.height - 4) / rows))
    return {cw=cw, ch=ch, x=1 + math.floor((frame.width - cw * columns) / 2),
        y=3 + math.floor((frame.height - 4 - ch * rows) / 2)}
end

-- Original six-by-six sprites use CC blit colours. Encode each size once.
local tiles = setmetatable({}, {__mode="k"})
function arcade.tile(frame, x, y, cw, ch, art)
    local key = cw * 10 + ch
    tiles[art] = tiles[art] or {}
    local lines = tiles[art][key]
    if not lines then
        lines = {}
        local box = pixelbox.new({
            getSize = function() return cw, ch end,
            setCursorPos = function() end,
            blit = function(chars, fg, bg) lines[#lines + 1] = {chars, fg, bg} end,
        }, colors.black)
        for py = 1, box.height do
            local row = art[1 + math.floor((py - 0.5) * 6 / box.height)]
            for px = 1, box.width do
                local col = 1 + math.floor((px - 0.5) * 6 / box.width)
                box.canvas[py][px] = 2 ^ tonumber(row:sub(col, col), 16)
            end
        end
        box:render()
        tiles[art][key] = lines
    end
    for dy, line in ipairs(lines) do
        for dx = 1, cw do
            ui.setCell(frame, x + dx - 1, y + dy - 1, line[1]:sub(dx, dx),
                2 ^ tonumber(line[2]:sub(dx, dx), 16), 2 ^ tonumber(line[3]:sub(dx, dx), 16))
        end
    end
end

-- PixelBox produces complete terminal rows. Keep them encoded all the way
-- through the shared differential flush; HUD rows still use normal cells.
function arcade.canvas(frame, top, rows)
    local box = frame.arcadeBox
    if not box or box.term_height ~= rows or frame.canvasTop ~= top then
        local y
        box = pixelbox.new({
            getSize = function() return frame.width, rows end,
            setCursorPos = function(_, row) y = top + row - 1 end,
            blit = function(chars, fg, bg)
                local line = frame.blitRows[y] or {}
                line[1], line[2], line[3] = chars, fg, bg
                frame.blitRows[y] = line
            end,
        }, colors.black)
        frame.arcadeBox, frame.canvasTop = box, top
    end
    frame.blitRows = frame.blitRows or {}
    return box
end

local function hit(frame, x, y)
    for _, zone in ipairs(frame.actions) do
        if x >= zone.x and x < zone.x + zone.w and y >= zone.y and y < zone.y + zone.h then
            return zone.id
        end
    end
end

local function run(screen, game, customPalette)
    local state = game.new(customPalette)
    local frame, timer, timerStart, swipeX, swipeY, pressed, pressedAt
    local dirty = true
    local function cancelTimer()
        if timer then os.cancelTimer(timer); timer = nil end
    end
    while true do
        if dirty then
            local w, h = screen.getSize()
            frame = ui.newBuffer(w, h, colors.white, colors.black, nil, frame)
            frame.actions = {}
            frame.ready = w >= 22 and h >= 14
        end
        local delay = frame.ready and game.delay and game.delay(state)
        if delay and not timer then
            timerStart = os.clock()
            timer = os.startTimer(delay)
        elseif not delay then cancelTimer() end

        if dirty then
            if frame.ready then
                game.draw(state, frame)
            else
                arcade.text(frame, 1, 1, "Need 22x14", colors.yellow)
                arcade.button(frame, 1, math.min(3, frame.height), math.min(frame.width, 6), 1, "back", "Back", colors.gray)
            end
            ui.flush(frame, screen)
            dirty = false
        end
        local event, a, b, c = os.pullEventRaw()
        local action
        if event == "terminate" then action = "back"
        elseif event == "key" then
            if a == keys.q or a == keys.backspace then action = "back"
            elseif frame.ready and game.keys then action = game.keys[a] end
        elseif event == "key_up" and frame.ready and game.keysUp then
            action = game.keysUp[a]
        elseif event == "mouse_click" and (a == 1 or a == 2) then
            action = hit(frame, b, c)
            swipeX, swipeY = nil, nil
            if action == "swipe" and game.swipe then
                if a == 1 then swipeX, swipeY = b, c end
                action = nil
            end
            if a == 2 and (type(action) ~= "number" or not game.rightClick) then action = nil end
            pressed, pressedAt = a == 1 and action or nil, os.clock()
        elseif event == "mouse_up" and a == 1 and not swipeX and pressed and game.release then
            -- Optional hold-to-move: the game learns which button was let go
            -- and how long it was held.
            action = game.release(state, pressed, os.clock() - pressedAt)
            pressed = nil
        elseif (event == "mouse_drag" or event == "mouse_up") and a == 1 and swipeX then
            action = game.swipe(b-swipeX, c-swipeY)
            if action or event == "mouse_up" then swipeX, swipeY = nil, nil end
        elseif event == "term_resize" then
            swipeX, swipeY = nil, nil
            dirty = true
        elseif event == "timer" and timer and a == timer then
            timer = nil
            if game.tick then
                dirty = game.tick(state, math.max(delay, os.clock()-timerStart))
            else
                game.step(state)
                dirty = true
            end
        end
        if action == "back" then cancelTimer(); return end
        if action then
            local result, redraw = game.input(state, action, event == "mouse_click" and a == 2)
            if result then cancelTimer(); return result end
            dirty = redraw ~= false
        end
    end
end

function arcade.run(screen, game)
    if not game.palette or not screen.getPaletteColor or not screen.setPaletteColor then
        return run(screen, game)
    end
    local saved = {}
    local ok, result = pcall(function()
        for colour, rgb in pairs(game.palette) do
            saved[colour] = {screen.getPaletteColor(colour)}
            screen.setPaletteColor(colour, rgb)
        end
        return run(screen, game, true)
    end)
    for colour, rgb in pairs(saved) do
        screen.setPaletteColor(colour, rgb[1], rgb[2], rgb[3])
    end
    if not ok then error(result, 0) end
    return result
end

return arcade
