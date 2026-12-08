local arcade = require("lib.arcade")
local ui = require("src.ui_buffer")
local console = {}

local games = {
    {
        title = "CC-Royale", colour = colors.blue,
        icon = {"ffffff","4f44f4","444444","144441","141141","111111"},
        play = function()
            if shell.run("/main.lua", "royale") then return true end
            -- The shell printed the error; keep it on screen until acknowledged.
            print("Tap or press a key for the menu")
            repeat
                local event = os.pullEventRaw()
            until event == "key" or event == "mouse_click" or event == "terminate"
            return false
        end,
    },
    {
        title = "Minesweeper", colour = colors.brown,
        icon = {"55555d","5dd5dd","dcddcc","cc1ccc","c1cc1c","cccccc"},
        play = function(screen) arcade.run(screen, require("games.minesweeper")) end,
    },
    {
        title = "Naga Snake", colour = colors.green,
        icon = {"cd55dc","dd5ddd","ee55ee","eeffee","00ff00","d0dd0d"},
        play = function(screen) arcade.run(screen, require("games.naga")) end,
    },
    {
        title = "Barrel Tower", colour = colors.purple,
        icon = {"dddddd","dfddfd","dddddd","d0000d","dddddd","dddddd"},
        play = function(screen) arcade.run(screen, require("games.tower")) end,
    },
    {
        title = "Flappy Chicken", colour = colors.cyan,
        icon = {"333000","00000f","000000","000011","3300ee","3311ee"},
        play = function(screen) arcade.run(screen, require("games.flappy")) end,
    },
}

function console.run()
    local screen = term.current()
    if not screen.isColor() then error("CC-Arcade needs a colour terminal", 0) end
    screen.setCursorBlink(false)
    local menu = {new=function() return {} end}
    local lastError
    function menu.draw(_, f)
        ui.centered(f, 1, "CC-ARCADE", colors.cyan)
        -- Centre the list between the title and the two error rows; on a
        -- short screen the entries close up to two rows apart.
        local step = 3 * #games - 1 <= f.height - 4 and 3 or 2
        local listHeight = step * #games - (step == 3 and 1 or 0)
        local y = math.max(3, 3 + math.floor((f.height - 5 - listHeight) / 2))
        for i, entry in ipairs(games) do
            local row = y + step * (i - 1)
            arcade.button(f, 2, row, f.width - 2, 2, i, "", entry.colour)
            arcade.tile(f, 3, row, 3, 2, entry.icon)
            arcade.text(f, 8, row + 1, entry.title, colors.white, entry.colour)
        end
        if lastError then
            -- Show the cause in two rows above the exit button. When the game
            -- list reaches down there, one row fits between title and list.
            local lines = ui.wrapWords(lastError, f.width)
            local compact = y + listHeight - 1 > f.height - 3
            for i = 1, math.min(compact and 1 or 2, #lines) do
                ui.centered(f, compact and 2 or f.height - 3 + i, lines[i]:sub(1, f.width), colors.yellow)
            end
        end
        arcade.button(f, 2, f.height, f.width - 2, 1, "back", "Exit to shell", colors.gray)
    end
    menu.input = function(_, choice) return choice end
    while true do
        local choice = arcade.run(screen, menu)
        if not choice then break end
        local ok, result = pcall(games[choice].play, screen)
        if not ok then
            lastError = "Error: " .. tostring(result)
        elseif result == false then
            lastError = games[choice].title .. " closed with an error"
        else
            lastError = nil
        end
    end
    screen.setBackgroundColor(colors.black)
    screen.setTextColor(colors.white)
    screen.clear()
    screen.setCursorPos(1, 1)
end

return console
