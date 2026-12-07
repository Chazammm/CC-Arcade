local util = require("src.util")
local ui = {}
ui.MIN_MONITOR_WIDTH = 45
ui.MIN_MONITOR_HEIGHT = 42

function ui.monitorSize(monitor)
    local width, height = monitor.getSize()
    for _, size in ipairs({width, height}) do
        assert(util.isFiniteNumber(size) and size >= 1 and size == math.floor(size),
            "Monitor dimensions must be finite positive integers")
    end
    assert(width ~= nil and height ~= nil, "Monitor dimensions are missing")
    return width, height
end

function ui.drawSizeWarning(buffer, minimumWidth, minimumHeight)
    local row = math.max(1, math.floor(buffer.height / 2))
    ui.centered(buffer, row, util.truncate("MONITOR TOO SMALL", buffer.width), colors.yellow, colors.black)
    ui.centered(buffer, row + 1, util.truncate(
        ("NEED %dx%d"):format(minimumWidth, minimumHeight), buffer.width), colors.white, colors.black)
end

function ui.newBuffer(
    width,
    height,
    defaultFg,
    defaultBg,
    skipZone,
    reusable
)
    local buffer = reusable
    if not buffer
        or buffer.width ~= width
        or buffer.height ~= height
    then
        buffer = {
            width = width,
            height = height,
            chars = {},
            fg = {},
            bg = {},
            flushChars = {},
            flushFg = {},
            flushBg = {},
            lastFlushLine = {},
        }
    end

    buffer.width = width
    buffer.height = height
    buffer.blitRows = nil

    for y = 1, height do
        local skipped = skipZone
            and y >= skipZone.y1
            and y <= skipZone.y2

        if skipped then
            buffer.chars[y] = nil
            buffer.fg[y] = nil
            buffer.bg[y] = nil
            buffer.lastFlushLine[y] = nil
        else
            local chars = buffer.chars[y] or {}
            local fg = buffer.fg[y] or {}
            local bg = buffer.bg[y] or {}
            buffer.chars[y] = chars
            buffer.fg[y] = fg
            buffer.bg[y] = bg

            for x = 1, width do
                chars[x] = " "
                fg[x] = defaultFg or colors.white
                bg[x] = defaultBg or colors.black
            end
        end
    end

    return buffer
end

function ui.setCell(buffer, x, y, char, fg, bg)
    x = math.floor(x)
    y = math.floor(y)
    if x < 1 or x > buffer.width or y < 1 or y > buffer.height then return end
    if not buffer.chars[y] then return end

    buffer.chars[y][x] = (char or " "):sub(1, 1)
    if fg then buffer.fg[y][x] = fg end
    if bg then buffer.bg[y][x] = bg end
end

function ui.fill(buffer, x1, y1, x2, y2, bg, char, fg)
    x1 = math.max(1, math.floor(x1))
    y1 = math.max(1, math.floor(y1))
    x2 = math.min(buffer.width, math.floor(x2))
    y2 = math.min(buffer.height, math.floor(y2))

    for y = y1, y2 do
        for x = x1, x2 do
            ui.setCell(
                buffer,
                x,
                y,
                char or " ",
                fg or colors.white,
                bg
            )
        end
    end
end

function ui.writeText(buffer, x, y, text, fg, bg)
    text = tostring(text or "")
    for i = 1, #text do
        ui.setCell(
            buffer,
            x + i - 1,
            y,
            text:sub(i, i),
            fg or colors.white,
            bg
        )
    end
end

function ui.wrapWords(text, maxWidth)
    local lines = {}
    local line = ""

    for word in tostring(text or ""):gmatch("%S+") do
        if line == "" then
            line = word
        elseif #line + 1 + #word <= maxWidth then
            line = line .. " " .. word
        else
            table.insert(lines, line)
            line = word
        end
    end

    if line ~= "" then table.insert(lines, line) end
    return lines
end

function ui.centered(buffer, y, text, fg, bg)
    local x = math.floor((buffer.width - #text) / 2) + 1
    ui.writeText(buffer, x, y, text, fg, bg)
end

-- Pixel canvases supply encoded rows. Text screens encode their cell buffers
-- here. Both paths use the same signature when suppressing terminal writes.
local function encodeRow(buffer, y)
    local raw = buffer.blitRows and buffer.blitRows[y]
    if raw then return raw[1], raw[2], raw[3] end

    local chars = buffer.flushChars[y] or {}
    local fg = buffer.flushFg[y] or {}
    local bg = buffer.flushBg[y] or {}
    buffer.flushChars[y], buffer.flushFg[y], buffer.flushBg[y] = chars, fg, bg
    for x = 1, buffer.width do
        chars[x] = buffer.chars[y][x]
        fg[x] = colors.toBlit(buffer.fg[y][x])
        bg[x] = colors.toBlit(buffer.bg[y][x])
    end
    return table.concat(chars), table.concat(fg), table.concat(bg)
end

function ui.flush(buffer, monitor, skipZone)
    for y = 1, buffer.height do
        if not skipZone or y < skipZone.y1 or y > skipZone.y2 then
            local chars, fg, bg = encodeRow(buffer, y)
            local signature = chars .. "\0" .. fg .. "\0" .. bg
            if buffer.lastFlushLine[y] ~= signature then
                monitor.setCursorPos(1, y)
                monitor.blit(chars, fg, bg)
                buffer.lastFlushLine[y] = signature
            end
        end
    end
end

return ui
